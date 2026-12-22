const path = require('node:path');
const express = require('express');
const { getDb } = require('../db/database');
const { authenticate } = require('../middleware/auth');
const { uploadMealImage } = require('../middleware/upload');
const {
  MODEL_DISCLAIMER,
  getAiStatus,
  analyzeMealImage,
  evaluateAllergensAgainstProfile,
} = require('../services/aiService');
const { safeJsonParse } = require('../utils/nutrition');

const router = express.Router();

const acceptImageUpload = uploadMealImage.fields([
  { name: 'file', maxCount: 1 },
  { name: 'image', maxCount: 1 },
]);

/**
 * @swagger
 * tags:
 *   - name: AI Integration
 *     description: FastAPI food recognition integration (POST {AI_SERVICE_URL}/predict) and dish-level allergy/nutrition lookup
 */

/**
 * @swagger
 * /api/ai/status:
 *   get:
 *     summary: Inspect FastAPI AI service status, reachability, and expected contract
 *     tags: [AI Integration]
 *     responses:
 *       200:
 *         description: Current AI service configuration, live /health status, and contract
 */
router.get('/status', async (_req, res, next) => {
  try {
    const status = await getAiStatus();
    return res.json(status);
  } catch (err) {
    return next(err);
  }
});

/**
 * @swagger
 * /api/ai/analyze-meal:
 *   post:
 *     summary: Recognize a meal photo via FastAPI AI service and return top 3 dish candidates with nutrition & may-contain allergens
 *     description: >
 *       Accepts `multipart/form-data` (image file under field `file` or `image`) or `application/json` (`imageBase64`).
 *       Forwards the image to `POST {AI_SERVICE_URL}/predict` in field `file` with a 30s timeout.
 *       Returns all 3 predictions so the user can confirm the dish, along with estimated nutrition and
 *       typical allergens the dish may contain. Returns HTTP 503 if the AI service is unreachable.
 *     tags: [AI Integration]
 *     security:
 *       - bearerAuth: []
 *     requestBody:
 *       required: true
 *       content:
 *         multipart/form-data:
 *           schema:
 *             type: object
 *             properties:
 *               file:
 *                 type: string
 *                 format: binary
 *                 description: Meal photo (JPEG, PNG, WEBP)
 *               image:
 *                 type: string
 *                 format: binary
 *                 description: Alternative image field name (also accepted)
 *         application/json:
 *           schema:
 *             type: object
 *             required: [imageBase64]
 *             properties:
 *               imageBase64:
 *                 type: string
 *                 description: Base64 encoded meal image
 *               filename:
 *                 type: string
 *                 example: meal.jpg
 *     responses:
 *       200:
 *         description: Top 3 dish predictions, estimated nutrition, and may-contain allergen notices
 *       400:
 *         description: Missing or invalid image
 *       503:
 *         description: AI recognition service is unavailable or timed out
 */
router.post('/analyze-meal', authenticate, acceptImageUpload, async (req, res, next) => {
  try {
    const db = getDb();
    const userAllergies = req.user.noAllergies ? [] : req.user.allergies;
    const uploadedFile = req.files?.file?.[0] || req.files?.image?.[0] || null;

    const imageBase64 = req.body?.imageBase64 || null;
    const filename = uploadedFile?.originalname || req.body?.filename || 'meal.jpg';
    const mimeType = uploadedFile?.mimetype || 'image/jpeg';
    const uploadedPath = uploadedFile ? uploadedFile.path : null;
    const imageUrl = uploadedFile ? `/uploads/${path.basename(uploadedFile.path)}` : null;

    const analysis = await analyzeMealImage({
      imagePath: uploadedPath,
      imageBase64,
      filename,
      mimeType,
      userAllergies,
    });

    const top = analysis.primaryMeal;
    const scanId = `scan-${Date.now()}`;

    db.prepare(`
      INSERT INTO scan_history (
        id, user_id, image_path, is_mock, model_version, dish_name, meal_name, meal_type,
        match_percent, accuracy, portion_grams, calories, protein_g, carbs_g, fats_g,
        ingredients_json, detected_allergens_json, matched_allergens_json, critical_ingredients_json,
        has_allergy_conflict, low_confidence, predictions_json, insight, raw_ai_response_json
      ) VALUES (?, ?, ?, 0, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, '[]', ?, ?, ?, ?, ?, ?, ?, ?)
    `).run(
      scanId,
      req.user.id,
      imageUrl,
      analysis.modelVersion,
      top.name,
      top.name,
      top.mealType,
      top.matchPercent,
      top.accuracy,
      top.portionGrams,
      top.calories,
      top.proteinG,
      top.carbsG,
      top.fatsG,
      JSON.stringify(top.typicalAllergens),
      JSON.stringify(top.matchedAllergens),
      JSON.stringify(top.typicalAllergens),
      top.hasAllergyConflict ? 1 : 0,
      analysis.lowConfidence ? 1 : 0,
      JSON.stringify(analysis.predictions),
      top.insight,
      JSON.stringify(analysis)
    );

    if (top.hasAllergyConflict && req.user.doctorCode) {
      const alertId = `alert-${Date.now()}`;
      const timeLabel = new Date().toLocaleTimeString('en-US', {
        hour: 'numeric',
        minute: '2-digit',
      });
      db.prepare(`
        INSERT INTO alerts (
          id, patient_id, doctor_code, type, title, time_label, item, detail, resolved
        ) VALUES (?, ?, ?, 'allergy', ?, ?, ?, ?, 0)
      `).run(
        alertId,
        req.user.id,
        req.user.doctorCode,
        `POTENTIAL ALLERGEN IN SCAN: ${top.matchedAllergens.join(', ').toUpperCase()}`,
        timeLabel,
        top.name,
        `Flag: ${top.name} may contain ${top.matchedAllergens.join(', ')}\nClinical note: Dish-level AI prediction matched patient allergy profile (${top.matchedAllergens.join(', ')}).`
      );
    }

    return res.json({
      scanId,
      modelVersion: analysis.modelVersion,
      lowConfidence: analysis.lowConfidence,
      confirmRequired: analysis.confirmRequired,
      disclaimer: analysis.disclaimer,
      imageUrl,
      predictions: analysis.predictions,
      meal: {
        id: scanId,
        label: top.label,
        dishName: top.name,
        mealName: top.name,
        mealType: top.mealType,
        confidence: top.confidence,
        matchPercent: top.matchPercent,
        accuracy: top.accuracy,
        portion: top.portion,
        portionGrams: top.portionGrams,
        calories: top.calories,
        proteinG: top.proteinG,
        carbsG: top.carbsG,
        fatsG: top.fatsG,
        isNutritionEstimate: top.isNutritionEstimate,
        typicalAllergens: top.typicalAllergens,
        mayContainText: top.mayContainText,
        insight: top.insight,
      },
      hasAllergyConflict: top.hasAllergyConflict,
      matchedAllergens: top.matchedAllergens,
      mayContainAllergens: top.typicalAllergens,
      allergyNotice: top.allergyNotice,
      profileNote: analysis.profileNote,
    });
  } catch (err) {
    return next(err);
  }
});

/**
 * @swagger
 * /api/ai/evaluate-food:
 *   post:
 *     summary: Evaluate a searched, confirmed, or custom food item against the user's allergies
 *     tags: [AI Integration]
 *     security:
 *       - bearerAuth: []
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [name, calories]
 *             properties:
 *               label:
 *                 type: string
 *                 example: pizza
 *               name:
 *                 type: string
 *                 example: Pizza
 *               calories:
 *                 type: integer
 *                 example: 660
 *               portionGrams:
 *                 type: integer
 *                 example: 260
 *               ingredients:
 *                 type: array
 *                 items:
 *                   type: string
 *                 example: ["Wheat Flour", "Mozzarella"]
 *               mealType:
 *                 type: string
 *                 example: Main Course
 *     responses:
 *       200:
 *         description: Food nutritional estimate and may-contain allergy evaluation
 */
router.post('/evaluate-food', authenticate, (req, res) => {
  const {
    label,
    name,
    calories,
    portionGrams = 250,
    ingredients = [],
    mealType = 'Searched Item',
  } = req.body || {};

  if (!name || calories === undefined) {
    return res.status(400).json({ error: 'name and calories are required' });
  }

  const db = getDb();
  const foodMatch = label
    ? db
        .prepare('SELECT * FROM foods WHERE lower(label) = ? OR lower(name) = ?')
        .get(String(label).trim().toLowerCase(), String(name).trim().toLowerCase())
    : db
        .prepare('SELECT * FROM foods WHERE lower(name) = ?')
        .get(String(name).trim().toLowerCase());

  const cal = Number(calories);
  const typicalAllergens = foodMatch
    ? safeJsonParse(foodMatch.typical_allergens_json, [])
    : [];
  const itemIngredients = foodMatch
    ? safeJsonParse(foodMatch.ingredients_json, [])
    : Array.isArray(ingredients)
      ? ingredients.map(String)
      : [];

  const meal = foodMatch
    ? {
        id: foodMatch.id,
        label: foodMatch.label || null,
        dishName: foodMatch.name,
        mealName: foodMatch.name,
        mealType: foodMatch.meal_type,
        portion: foodMatch.portion,
        portionGrams: foodMatch.portion_grams,
        calories: foodMatch.kcal,
        proteinG: foodMatch.protein_g,
        carbsG: foodMatch.carbs_g,
        fatsG: foodMatch.fats_g,
        isNutritionEstimate: Boolean(foodMatch.is_estimate),
        typicalAllergens,
        insight: foodMatch.is_estimate
          ? 'Matched against FoodLens catalog (standard-serving nutrition estimate).'
          : 'Matched against FoodLens nutrition catalog.',
      }
    : {
        id: `custom_${Date.now()}`,
        label: label || null,
        dishName: String(name).trim(),
        mealName: String(name).trim(),
        mealType,
        portion: `${Math.round(Number(portionGrams))}g`,
        portionGrams: Math.round(Number(portionGrams)),
        calories: Math.round(cal),
        proteinG: Math.round((cal * 0.2) / 4),
        carbsG: Math.round((cal * 0.45) / 4),
        fatsG: Math.round((cal * 0.35) / 9),
        isNutritionEstimate: true,
        typicalAllergens: [],
        insight: 'Estimated nutritional breakdown based on selected item.',
      };

  const userAllergies = req.user.noAllergies ? [] : req.user.allergies;
  const allergyEval = evaluateAllergensAgainstProfile({
    dishName: meal.dishName,
    typicalAllergens,
    ingredients: itemIngredients,
    userAllergies,
    extraSearchableTexts: [meal.dishName, meal.mealName],
  });

  return res.json({
    disclaimer: MODEL_DISCLAIMER,
    meal: {
      ...meal,
      mayContainText: allergyEval.mayContainText,
    },
    ...allergyEval,
  });
});

/**
 * @swagger
 * /api/ai/scans:
 *   get:
 *     summary: List current user's AI meal scan history
 *     tags: [AI Integration]
 *     security:
 *       - bearerAuth: []
 *     responses:
 *       200:
 *         description: List of past scans
 */
router.get('/scans', authenticate, (req, res) => {
  const db = getDb();
  const rows = db
    .prepare('SELECT * FROM scan_history WHERE user_id = ? ORDER BY created_at DESC LIMIT 50')
    .all(req.user.id);

  const scans = rows.map((row) => ({
    scanId: row.id,
    modelVersion: row.model_version,
    imageUrl: row.image_path,
    dishName: row.dish_name,
    mealName: row.meal_name,
    mealType: row.meal_type,
    matchPercent: row.match_percent,
    accuracy: row.accuracy,
    portionGrams: row.portion_grams,
    calories: row.calories,
    proteinG: row.protein_g,
    carbsG: row.carbs_g,
    fatsG: row.fats_g,
    typicalAllergens: safeJsonParse(row.detected_allergens_json, []),
    matchedAllergens: safeJsonParse(row.matched_allergens_json, []),
    hasAllergyConflict: Boolean(row.has_allergy_conflict),
    lowConfidence: Boolean(row.low_confidence),
    predictions: safeJsonParse(row.predictions_json, []),
    insight: row.insight,
    createdAt: row.created_at,
  }));

  return res.json({ scans });
});

module.exports = router;
