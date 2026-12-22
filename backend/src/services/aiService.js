const fs = require('node:fs');
const path = require('node:path');
const env = require('../config/env');
const {
  lookupDishByLabel,
  MISSING_FROM_ORIGINAL_CATALOG,
} = require('../data/dishNutritionCatalog');

/**
 * ============================================================================
 * AI MODEL INTEGRATION SERVICE (FastAPI Food_Lens_Model Gateway)
 * ============================================================================
 *
 * Calls POST {AI_SERVICE_URL}/predict with multipart/form-data (`file` field).
 * Expected FastAPI response:
 *   {
 *     "predictions": [
 *       { "label": "pizza", "name": "Pizza", "confidence": 0.93 },
 *       ... (3 items)
 *     ],
 *     "low_confidence": false
 *   }
 *
 * IMPORTANT:
 * - The model only recognizes the dish class, NOT its actual ingredients.
 * - Nutrition & allergens are matched by dish label from the 101-class catalog.
 * - Never claims a dish is "safe" or "allergen-free" — always reports what the
 *   dish "may contain".
 * - Never falls back to mock data silently; returns 503 if the AI service is down.
 * ============================================================================
 */

class AiServiceError extends Error {
  constructor(message, statusCode = 503, details = null) {
    super(message);
    this.name = 'AiServiceError';
    this.statusCode = statusCode;
    this.details = details;
  }
}

const ALLERGEN_SYNONYMS = {
  peanuts: ['peanut', 'peanuts', 'peanut oil', 'groundnut'],
  'tree nuts': [
    'tree nut',
    'tree nuts',
    'almond',
    'almonds',
    'walnut',
    'walnuts',
    'cashew',
    'cashews',
    'pecan',
    'pistachio',
    'hazelnut',
  ],
  dairy: [
    'dairy',
    'milk',
    'cheese',
    'butter',
    'yogurt',
    'whey',
    'cream',
    'mozzarella',
    'parmesan',
    'cheddar',
    'lactose',
  ],
  gluten: ['gluten', 'wheat', 'flour', 'bread', 'pasta', 'croutons', 'barley', 'rye'],
  shellfish: [
    'shellfish',
    'shrimp',
    'prawn',
    'oyster',
    'crab',
    'lobster',
    'clam',
    'mussel',
    'scallop',
  ],
  eggs: ['egg', 'eggs', 'mayonnaise'],
  soy: ['soy', 'soya', 'tofu', 'edamame', 'soybean'],
  fish: ['fish', 'salmon', 'tuna', 'anchovy', 'cod', 'tilapia'],
  sesame: ['sesame', 'tahini'],
};

const MODEL_DISCLAIMER =
  'The AI model only recognizes the dish name from the photo, not its actual ingredients. Dishes may contain unlisted or cross-contact allergens.';

async function getAiStatus() {
  const configured = Boolean(env.aiServiceUrl);
  let reachable = false;
  let aiHealth = null;
  let healthError = null;

  if (configured) {
    try {
      const resp = await fetch(`${env.aiServiceUrl}/health`, {
        method: 'GET',
        signal: AbortSignal.timeout(3000),
      });
      if (resp.ok) {
        aiHealth = await resp.json().catch(() => null);
        reachable = true;
      } else {
        healthError = `HTTP ${resp.status}`;
      }
    } catch (err) {
      healthError = err.message;
    }
  }

  return {
    aiServiceConfigured: configured,
    aiServiceUrl: configured ? env.aiServiceUrl : null,
    predictEndpoint: configured ? `${env.aiServiceUrl}/predict` : null,
    timeoutMs: env.aiTimeoutMs,
    reachable,
    aiHealth,
    healthError,
    catalogCoverage: {
      totalModelClasses: 101,
      addedEstimateCount: MISSING_FROM_ORIGINAL_CATALOG.length,
    },
    expectedContract: {
      method: 'POST',
      url: `${env.aiServiceUrl || 'http://localhost:8001'}/predict`,
      contentType: 'multipart/form-data',
      fieldName: 'file',
      responseExample: {
        predictions: [
          { label: 'pizza', name: 'Pizza', confidence: 0.93 },
          { label: 'lasagna', name: 'Lasagna', confidence: 0.04 },
          { label: 'garlic_bread', name: 'Garlic Bread', confidence: 0.01 },
        ],
        low_confidence: false,
      },
    },
  };
}

function decodeBase64Image(imageBase64) {
  if (!imageBase64 || typeof imageBase64 !== 'string') return null;
  const match = imageBase64.match(/^data:([^;]+);base64,(.+)$/);
  if (match) {
    return {
      mimeType: match[1],
      buffer: Buffer.from(match[2], 'base64'),
    };
  }
  return {
    mimeType: 'image/jpeg',
    buffer: Buffer.from(imageBase64, 'base64'),
  };
}

function formatMayContainText(dishName, typicalAllergens) {
  if (typicalAllergens.length > 0) {
    return `${dishName} may contain: ${typicalAllergens.join(', ')}. Exact ingredients are not inspected by the AI model.`;
  }
  return `${dishName} may contain undeclared or cross-contact allergens. Exact ingredients are not inspected by the AI model.`;
}

function evaluateAllergensAgainstProfile({
  dishName = 'This dish',
  typicalAllergens = [],
  ingredients = [],
  userAllergies = [],
  extraSearchableTexts = [],
}) {
  const matchedAllergens = [];
  const matchedTriggers = [];
  const searchableTexts = [...typicalAllergens, ...ingredients, ...extraSearchableTexts];

  for (const allergy of userAllergies) {
    const normalizedAllergy = String(allergy || '').trim().toLowerCase();
    if (!normalizedAllergy) continue;

    const terms = new Set([
      normalizedAllergy,
      ...(ALLERGEN_SYNONYMS[normalizedAllergy] || []),
    ]);

    let allergyHit = false;
    for (const rawText of searchableTexts) {
      const normalizedText = String(rawText || '').toLowerCase();
      if (!normalizedText) continue;

      const matched = Array.from(terms).some(
        (term) => normalizedText.includes(term) || term.includes(normalizedText)
      );
      if (matched) {
        allergyHit = true;
        if (!matchedTriggers.includes(rawText)) {
          matchedTriggers.push(rawText);
        }
      }
    }

    if (allergyHit && !matchedAllergens.includes(allergy)) {
      matchedAllergens.push(allergy);
    }
  }

  const hasAllergyConflict = matchedAllergens.length > 0;
  const mayContainText = formatMayContainText(dishName, typicalAllergens);

  const allergyNotice = hasAllergyConflict
    ? `Warning: ${dishName} may contain ${matchedAllergens.join(', ')}, which matches your allergy profile. ${MODEL_DISCLAIMER}`
    : `${mayContainText} Verify ingredients before eating.`;

  const profileNote =
    userAllergies.length > 0
      ? `Allergy check active (${userAllergies.join(', ')}). Dish-level estimate only: foods may contain unlisted allergens.`
      : 'No declared allergies on profile. Dish-level estimate only: foods may contain unlisted allergens.';

  return {
    hasAllergyConflict,
    matchedAllergens,
    mayContainAllergens: typicalAllergens,
    matchedTriggers,
    mayContainText,
    allergyNotice,
    profileNote,
  };
}

function enrichPrediction(rawPred, rank, userAllergies = []) {
  const label = String(rawPred.label || '').trim().toLowerCase();
  const displayName =
    String(rawPred.name || '').trim() ||
    label
      .split('_')
      .map((w) => w.charAt(0).toUpperCase() + w.slice(1))
      .join(' ') ||
    'Unknown Dish';

  const confidence = Number(rawPred.confidence ?? 0);
  const matchPercent = Math.round(confidence * 1000) / 10;
  const accuracy = Math.round(confidence * 100);

  const catalogMatch = lookupDishByLabel(label);
  const typicalAllergens = catalogMatch ? catalogMatch.typicalAllergens : [];
  const isNutritionEstimate = catalogMatch ? catalogMatch.isEstimate : true;

  const allergyEval = evaluateAllergensAgainstProfile({
    dishName: catalogMatch ? catalogMatch.name : displayName,
    typicalAllergens,
    userAllergies,
    extraSearchableTexts: [displayName, label.replace(/_/g, ' ')],
  });

  return {
    rank,
    label,
    name: displayName,
    confidence,
    matchPercent,
    accuracy,
    mealType: catalogMatch ? catalogMatch.mealType : 'General Meal',
    portion: catalogMatch ? catalogMatch.portion : '250g',
    portionGrams: catalogMatch ? catalogMatch.portionGrams : 250,
    calories: catalogMatch ? catalogMatch.calories : 350,
    proteinG: catalogMatch ? catalogMatch.proteinG : 15,
    carbsG: catalogMatch ? catalogMatch.carbsG : 40,
    fatsG: catalogMatch ? catalogMatch.fatsG : 14,
    isNutritionEstimate,
    typicalAllergens,
    mayContainText: allergyEval.mayContainText,
    hasAllergyConflict: allergyEval.hasAllergyConflict,
    matchedAllergens: allergyEval.matchedAllergens,
    allergyNotice: allergyEval.allergyNotice,
    insight: `${allergyEval.mayContainText}${isNutritionEstimate ? ' Nutrition values are standard-serving estimates.' : ''}`,
  };
}

async function callExternalAiModel({ imageBuffer, filename, mimeType }) {
  if (!env.aiServiceUrl) {
    throw new AiServiceError(
      'AI recognition service URL (AI_SERVICE_URL) is not configured.',
      503
    );
  }

  const predictUrl = `${env.aiServiceUrl}/predict`;
  const form = new FormData();
  const blob = new Blob([imageBuffer], { type: mimeType || 'image/jpeg' });
  form.append('file', blob, filename || 'meal.jpg');

  let response;
  try {
    response = await fetch(predictUrl, {
      method: 'POST',
      body: form,
      signal: AbortSignal.timeout(env.aiTimeoutMs),
    });
  } catch (err) {
    const isTimeout = err?.name === 'TimeoutError' || err?.name === 'AbortError';
    throw new AiServiceError(
      isTimeout
        ? `AI recognition service timed out after ${env.aiTimeoutMs}ms at ${predictUrl}.`
        : `AI recognition service is unavailable at ${predictUrl}. Please ensure the FastAPI model server is running.`,
      503,
      err.message
    );
  }

  if (!response.ok) {
    const bodyText = await response.text().catch(() => '');
    if (response.status === 400 || response.status === 413) {
      throw new AiServiceError(
        `AI service rejected the uploaded image (HTTP ${response.status}).`,
        response.status,
        bodyText.slice(0, 500)
      );
    }
    throw new AiServiceError(
      `AI recognition service is unavailable (upstream HTTP ${response.status}).`,
      503,
      bodyText.slice(0, 500)
    );
  }

  let json;
  try {
    json = await response.json();
  } catch {
    throw new AiServiceError('AI service returned invalid JSON.', 503);
  }

  if (!json || !Array.isArray(json.predictions) || json.predictions.length === 0) {
    throw new AiServiceError(
      'AI service returned an unexpected response format (missing predictions array).',
      503
    );
  }

  return json;
}

/**
 * Main AI meal analysis entrypoint.
 * Always calls the configured FastAPI AI service (POST {AI_SERVICE_URL}/predict)
 * with the uploaded image in multipart field "file". Never falls back to mock data.
 */
async function analyzeMealImage({
  imagePath = null,
  imageBase64 = null,
  filename = 'meal.jpg',
  mimeType = 'image/jpeg',
  userAllergies = [],
}) {
  let buffer = null;
  let resolvedMime = mimeType;

  if (imagePath && fs.existsSync(imagePath)) {
    buffer = fs.readFileSync(imagePath);
    filename = path.basename(imagePath);
  } else if (imageBase64) {
    const decoded = decodeBase64Image(imageBase64);
    buffer = decoded?.buffer || null;
    resolvedMime = decoded?.mimeType || mimeType;
  }

  if (!buffer) {
    throw new AiServiceError(
      'An image file (multipart/form-data field "file" or "image") or imageBase64 payload is required.',
      400
    );
  }

  const rawAi = await callExternalAiModel({
    imageBuffer: buffer,
    filename,
    mimeType: resolvedMime,
  });

  const predictions = rawAi.predictions
    .slice(0, 3)
    .map((pred, idx) => enrichPrediction(pred, idx + 1, userAllergies));

  const top = predictions[0];
  const lowConfidence = Boolean(rawAi.low_confidence);

  return {
    modelVersion: 'foodlens-keras-top3',
    lowConfidence,
    confirmRequired: true,
    disclaimer: MODEL_DISCLAIMER,
    predictions,
    primaryMeal: top,
    profileNote:
      userAllergies.length > 0
        ? `Allergy check active (${userAllergies.join(', ')}). Dish-level estimate only: foods may contain unlisted allergens.`
        : 'No declared allergies on profile. Dish-level estimate only: foods may contain unlisted allergens.',
  };
}

module.exports = {
  AiServiceError,
  MODEL_DISCLAIMER,
  getAiStatus,
  analyzeMealImage,
  evaluateAllergensAgainstProfile,
};
