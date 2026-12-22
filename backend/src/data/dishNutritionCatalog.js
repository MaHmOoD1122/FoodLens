/**
 * Nutrition and typical allergen estimates for all 101 Food-101 classes
 * defined in Food_Lens_Model/class_names.json.
 *
 * IMPORTANT:
 * - The AI model only predicts the dish name/label, NOT its actual ingredients.
 * - Nutritional values are standard-serving estimates (marked `isEstimate: true`
 *   for dishes added beyond the original 17-item app seed).
 * - `typicalAllergens` represents allergens that a dish MAY CONTAIN.
 */

const ORIGINAL_SEED_LABEL_MAP = new Set(['caesar_salad']);

function entry(label, mealType, portionGrams, calories, proteinG, carbsG, fatsG, typicalAllergens) {
  const name = label
    .split('_')
    .map((w) => w.charAt(0).toUpperCase() + w.slice(1))
    .join(' ');
  const isEstimate = !ORIGINAL_SEED_LABEL_MAP.has(label);
  return {
    label,
    name,
    mealType,
    portion: `${portionGrams}g`,
    portionGrams,
    calories,
    proteinG,
    carbsG,
    fatsG,
    typicalAllergens,
    isEstimate,
    addedAsEstimate: isEstimate,
  };
}

const ALL_DISHES = [
  entry('apple_pie', 'Dessert', 150, 360, 3, 52, 16, ['Gluten', 'Dairy', 'Eggs']),
  entry('baby_back_ribs', 'Main Course', 280, 620, 42, 24, 40, ['Soy']),
  entry('baklava', 'Dessert', 85, 360, 6, 40, 20, ['Tree Nuts', 'Gluten', 'Dairy']),
  entry('beef_carpaccio', 'Appetizer', 140, 240, 24, 2, 15, ['Dairy']),
  entry('beef_tartare', 'Appetizer', 160, 280, 25, 4, 18, ['Eggs', 'Fish']),
  entry('beet_salad', 'Salad', 220, 230, 7, 20, 14, ['Dairy', 'Tree Nuts']),
  entry('beignets', 'Dessert', 130, 410, 7, 54, 18, ['Gluten', 'Dairy', 'Eggs']),
  entry('bibimbap', 'Main Course', 420, 580, 24, 76, 18, ['Eggs', 'Soy', 'Sesame', 'Gluten']),
  entry('bread_pudding', 'Dessert', 180, 410, 10, 56, 16, ['Gluten', 'Dairy', 'Eggs']),
  entry('breakfast_burrito', 'Breakfast', 260, 540, 24, 48, 28, ['Gluten', 'Eggs', 'Dairy']),
  entry('bruschetta', 'Appetizer', 140, 240, 6, 30, 10, ['Gluten', 'Dairy']),
  entry('caesar_salad', 'Salad', 250, 360, 18, 16, 24, ['Dairy', 'Eggs', 'Fish', 'Gluten']),
  entry('cannoli', 'Dessert', 110, 330, 7, 34, 18, ['Gluten', 'Dairy', 'Eggs', 'Tree Nuts']),
  entry('caprese_salad', 'Salad', 200, 280, 14, 8, 22, ['Dairy']),
  entry('carrot_cake', 'Dessert', 150, 460, 6, 58, 23, ['Gluten', 'Dairy', 'Eggs', 'Tree Nuts']),
  entry('ceviche', 'Seafood', 200, 210, 26, 12, 6, ['Fish', 'Shellfish']),
  entry('cheesecake', 'Dessert', 150, 480, 8, 40, 32, ['Dairy', 'Eggs', 'Gluten']),
  entry('cheese_plate', 'Appetizer', 180, 520, 26, 18, 38, ['Dairy', 'Tree Nuts', 'Gluten']),
  entry('chicken_curry', 'Main Course', 350, 520, 34, 36, 26, ['Dairy', 'Tree Nuts']),
  entry('chicken_quesadilla', 'Main Course', 240, 560, 32, 42, 28, ['Gluten', 'Dairy']),
  entry('chicken_wings', 'Main Course', 220, 540, 36, 14, 38, ['Soy', 'Dairy', 'Gluten']),
  entry('chocolate_cake', 'Dessert', 140, 490, 6, 62, 24, ['Gluten', 'Dairy', 'Eggs', 'Soy']),
  entry('chocolate_mousse', 'Dessert', 130, 360, 5, 30, 25, ['Dairy', 'Eggs', 'Soy']),
  entry('churros', 'Dessert', 120, 420, 5, 50, 22, ['Gluten', 'Dairy', 'Eggs']),
  entry('clam_chowder', 'Soup', 320, 360, 14, 30, 20, ['Shellfish', 'Dairy', 'Gluten']),
  entry('club_sandwich', 'Main Course', 270, 550, 30, 44, 28, ['Gluten', 'Eggs', 'Dairy']),
  entry('crab_cakes', 'Seafood', 180, 380, 24, 22, 22, ['Shellfish', 'Eggs', 'Gluten', 'Dairy']),
  entry('creme_brulee', 'Dessert', 140, 390, 6, 34, 26, ['Dairy', 'Eggs']),
  entry('croque_madame', 'Breakfast', 260, 590, 30, 38, 35, ['Gluten', 'Dairy', 'Eggs']),
  entry('cup_cakes', 'Dessert', 95, 350, 4, 48, 16, ['Gluten', 'Dairy', 'Eggs']),
  entry('deviled_eggs', 'Appetizer', 120, 240, 12, 3, 20, ['Eggs']),
  entry('donuts', 'Dessert', 90, 340, 4, 42, 18, ['Gluten', 'Dairy', 'Eggs', 'Soy']),
  entry('dumplings', 'Appetizer', 200, 340, 14, 42, 12, ['Gluten', 'Soy', 'Sesame']),
  entry('edamame', 'Snack', 150, 180, 17, 13, 8, ['Soy']),
  entry('eggs_benedict', 'Breakfast', 250, 560, 24, 32, 38, ['Eggs', 'Gluten', 'Dairy']),
  entry('escargots', 'Appetizer', 140, 290, 16, 6, 22, ['Shellfish', 'Dairy']),
  entry('falafel', 'Main Course', 180, 380, 14, 40, 18, ['Sesame', 'Gluten']),
  entry('filet_mignon', 'Main Course', 220, 520, 46, 2, 36, ['Dairy']),
  entry('fish_and_chips', 'Seafood', 340, 690, 32, 64, 34, ['Fish', 'Gluten']),
  entry('foie_gras', 'Appetizer', 100, 420, 12, 6, 38, ['Gluten']),
  entry('french_fries', 'Snack', 170, 430, 5, 54, 21, []),
  entry('french_onion_soup', 'Soup', 320, 340, 14, 28, 18, ['Dairy', 'Gluten']),
  entry('french_toast', 'Breakfast', 210, 440, 12, 54, 19, ['Gluten', 'Eggs', 'Dairy']),
  entry('fried_calamari', 'Appetizer', 180, 410, 20, 34, 22, ['Shellfish', 'Gluten', 'Eggs']),
  entry('fried_rice', 'Main Course', 320, 520, 16, 68, 20, ['Eggs', 'Soy', 'Sesame']),
  entry('frozen_yogurt', 'Dessert', 170, 220, 6, 40, 4, ['Dairy']),
  entry('garlic_bread', 'Appetizer', 120, 350, 8, 42, 16, ['Gluten', 'Dairy']),
  entry('gnocchi', 'Main Course', 280, 440, 12, 68, 13, ['Gluten', 'Eggs', 'Dairy']),
  entry('greek_salad', 'Salad', 250, 290, 10, 14, 22, ['Dairy']),
  entry('grilled_cheese_sandwich', 'Main Course', 180, 470, 18, 38, 27, ['Gluten', 'Dairy']),
  entry('grilled_salmon', 'Seafood', 220, 410, 42, 2, 25, ['Fish']),
  entry('guacamole', 'Appetizer', 150, 240, 3, 13, 21, []),
  entry('gyoza', 'Appetizer', 180, 320, 13, 38, 12, ['Gluten', 'Soy', 'Sesame']),
  entry('hamburger', 'Main Course', 230, 600, 32, 44, 32, ['Gluten', 'Dairy', 'Sesame', 'Eggs']),
  entry('hot_and_sour_soup', 'Soup', 300, 190, 10, 18, 8, ['Soy', 'Eggs', 'Sesame', 'Gluten']),
  entry('hot_dog', 'Main Course', 160, 410, 14, 32, 24, ['Gluten', 'Soy']),
  entry('huevos_rancheros', 'Breakfast', 280, 460, 20, 38, 25, ['Eggs', 'Dairy']),
  entry('hummus', 'Appetizer', 150, 260, 10, 22, 15, ['Sesame']),
  entry('ice_cream', 'Dessert', 140, 310, 5, 34, 17, ['Dairy', 'Eggs']),
  entry('lasagna', 'Main Course', 340, 580, 28, 48, 30, ['Gluten', 'Dairy', 'Eggs']),
  entry('lobster_bisque', 'Soup', 300, 380, 16, 18, 28, ['Shellfish', 'Dairy']),
  entry('lobster_roll_sandwich', 'Seafood', 220, 490, 26, 38, 26, ['Shellfish', 'Gluten', 'Eggs', 'Dairy']),
  entry('macaroni_and_cheese', 'Main Course', 280, 520, 20, 48, 27, ['Gluten', 'Dairy']),
  entry('macarons', 'Dessert', 70, 280, 5, 42, 11, ['Tree Nuts', 'Eggs', 'Dairy']),
  entry('miso_soup', 'Soup', 250, 90, 6, 10, 3, ['Soy', 'Fish']),
  entry('mussels', 'Seafood', 260, 310, 30, 12, 14, ['Shellfish', 'Dairy']),
  entry('nachos', 'Appetizer', 260, 590, 20, 54, 33, ['Dairy']),
  entry('omelette', 'Breakfast', 200, 340, 22, 4, 26, ['Eggs', 'Dairy']),
  entry('onion_rings', 'Appetizer', 160, 420, 6, 48, 22, ['Gluten', 'Dairy', 'Eggs']),
  entry('oysters', 'Seafood', 180, 160, 18, 8, 5, ['Shellfish']),
  entry('pad_thai', 'Main Course', 360, 580, 22, 66, 24, ['Peanuts', 'Shellfish', 'Eggs', 'Soy', 'Fish']),
  entry('paella', 'Main Course', 380, 590, 34, 66, 20, ['Shellfish', 'Fish']),
  entry('pancakes', 'Breakfast', 220, 460, 10, 72, 14, ['Gluten', 'Dairy', 'Eggs']),
  entry('panna_cotta', 'Dessert', 150, 350, 5, 28, 24, ['Dairy']),
  entry('peking_duck', 'Main Course', 260, 560, 32, 34, 32, ['Gluten', 'Soy', 'Sesame']),
  entry('pho', 'Soup', 450, 430, 28, 54, 10, ['Fish', 'Soy']),
  entry('pizza', 'Main Course', 260, 660, 26, 76, 28, ['Gluten', 'Dairy']),
  entry('pork_chop', 'Main Course', 230, 440, 38, 4, 30, ['Dairy']),
  entry('poutine', 'Main Course', 320, 680, 20, 64, 38, ['Dairy', 'Gluten']),
  entry('prime_rib', 'Main Course', 280, 690, 48, 2, 54, []),
  entry('pulled_pork_sandwich', 'Main Course', 260, 560, 30, 52, 24, ['Gluten', 'Soy']),
  entry('ramen', 'Soup', 480, 540, 24, 64, 20, ['Gluten', 'Eggs', 'Soy', 'Sesame', 'Fish']),
  entry('ravioli', 'Main Course', 280, 470, 18, 54, 20, ['Gluten', 'Dairy', 'Eggs']),
  entry('red_velvet_cake', 'Dessert', 150, 490, 6, 60, 25, ['Gluten', 'Dairy', 'Eggs']),
  entry('risotto', 'Main Course', 300, 480, 14, 60, 20, ['Dairy']),
  entry('samosa', 'Appetizer', 160, 380, 8, 44, 19, ['Gluten']),
  entry('sashimi', 'Seafood', 160, 220, 36, 2, 7, ['Fish', 'Soy']),
  entry('scallops', 'Seafood', 180, 270, 28, 8, 14, ['Shellfish', 'Dairy']),
  entry('seaweed_salad', 'Salad', 150, 130, 3, 18, 5, ['Sesame', 'Soy']),
  entry('shrimp_and_grits', 'Main Course', 340, 560, 28, 46, 28, ['Shellfish', 'Dairy']),
  entry('spaghetti_bolognese', 'Main Course', 340, 560, 26, 66, 20, ['Gluten', 'Dairy']),
  entry('spaghetti_carbonara', 'Main Course', 320, 620, 24, 60, 31, ['Gluten', 'Eggs', 'Dairy']),
  entry('spring_rolls', 'Appetizer', 160, 280, 8, 34, 12, ['Gluten', 'Soy', 'Sesame', 'Shellfish']),
  entry('steak', 'Main Course', 240, 540, 48, 0, 38, ['Dairy']),
  entry('strawberry_shortcake', 'Dessert', 150, 380, 5, 52, 17, ['Gluten', 'Dairy', 'Eggs']),
  entry('sushi', 'Seafood', 240, 360, 16, 56, 7, ['Fish', 'Shellfish', 'Soy', 'Sesame']),
  entry('tacos', 'Main Course', 220, 450, 22, 40, 22, ['Dairy', 'Gluten']),
  entry('takoyaki', 'Appetizer', 180, 350, 14, 40, 14, ['Shellfish', 'Gluten', 'Eggs', 'Soy', 'Fish']),
  entry('tiramisu', 'Dessert', 150, 420, 7, 44, 24, ['Dairy', 'Eggs', 'Gluten']),
  entry('tuna_tartare', 'Seafood', 160, 240, 28, 6, 11, ['Fish', 'Soy', 'Sesame']),
  entry('waffles', 'Breakfast', 200, 470, 10, 62, 20, ['Gluten', 'Dairy', 'Eggs']),
];

const DISH_NUTRITION_CATALOG = Object.fromEntries(ALL_DISHES.map((d) => [d.label, d]));
const MISSING_FROM_ORIGINAL_CATALOG = ALL_DISHES.filter((d) => d.isEstimate).map((d) => d.label);

function lookupDishByLabel(label) {
  const normalized = String(label || '')
    .trim()
    .toLowerCase()
    .replace(/\s+/g, '_');
  if (DISH_NUTRITION_CATALOG[normalized]) {
    return DISH_NUTRITION_CATALOG[normalized];
  }
  return null;
}

module.exports = {
  ALL_DISHES,
  DISH_NUTRITION_CATALOG,
  MISSING_FROM_ORIGINAL_CATALOG,
  lookupDishByLabel,
};
