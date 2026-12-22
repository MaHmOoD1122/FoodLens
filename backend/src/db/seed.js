const bcrypt = require('bcryptjs');
const { defaultMacroTargets, todayDateString } = require('../utils/nutrition');
const { ALL_DISHES } = require('../data/dishNutritionCatalog');

function seedFoodsCatalog(db) {
  const upsertFood = db.prepare(`
    INSERT INTO foods (
      id, label, name, portion, portion_grams, kcal, protein_g, carbs_g, fats_g,
      ingredients_json, typical_allergens_json, is_estimate, meal_type
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ON CONFLICT(id) DO UPDATE SET
      label = COALESCE(foods.label, excluded.label),
      typical_allergens_json = CASE
        WHEN foods.typical_allergens_json = '[]' THEN excluded.typical_allergens_json
        ELSE foods.typical_allergens_json
      END
  `);

  // Original 17 app catalog foods (is_estimate = 0)
  const originalFoods = [
    ['food-1', null, 'Grilled Salmon Salad', '320g', 320, 420, 35, 12, 24, ['Grilled Salmon', 'Mixed Greens', 'Olive Oil', 'Cherry Tomatoes'], ['Fish'], 0, 'High Protein • Salad'],
    ['food-2', null, 'Oatmeal with berries', '280g', 280, 340, 14, 54, 7, ['Rolled Oats', 'Blueberries', 'Strawberries', 'Almond Milk'], ['Tree Nuts', 'Gluten'], 0, 'Breakfast'],
    ['food-3', null, 'Apple & almonds', '150g', 150, 210, 6, 24, 10, ['Apple', 'Almonds'], ['Tree Nuts'], 0, 'Snack'],
    ['food-4', null, 'Margherita pizza', '260g', 260, 690, 26, 78, 28, ['Wheat Flour', 'Mozzarella Dairy', 'Tomato Sauce', 'Basil'], ['Gluten', 'Dairy'], 0, 'Main Course'],
    ['food-5', null, 'Chicken rice bowl', '300g', 300, 560, 38, 62, 14, ['Chicken Breast', 'Jasmine Rice', 'Broccoli', 'Soy Sauce'], ['Soy', 'Gluten'], 0, 'Main Course'],
    ['food-6', null, 'Greek yogurt', '170g', 170, 130, 17, 9, 2, ['Greek Yogurt Dairy'], ['Dairy'], 0, 'Snack'],
    ['food-7', null, 'Scrambled eggs', '120g', 120, 220, 15, 2, 16, ['Eggs', 'Butter Dairy'], ['Eggs', 'Dairy'], 0, 'Breakfast'],
    ['food-8', null, 'Avocado toast', '160g', 160, 310, 9, 32, 16, ['Whole Wheat Bread', 'Avocado', 'Sesame Seeds'], ['Gluten', 'Sesame'], 0, 'Breakfast'],
    ['food-9', 'caesar_salad', 'Caesar salad', '250g', 250, 360, 18, 16, 24, ['Romaine Lettuce', 'Parmesan Dairy', 'Eggs', 'Anchovy Fish', 'Wheat Croutons'], ['Dairy', 'Eggs', 'Fish', 'Gluten'], 0, 'Salad'],
    ['food-10', null, 'Beef burger', '230g', 230, 640, 34, 46, 34, ['Beef Patty', 'Wheat Bun', 'Cheddar Dairy', 'Sesame Seeds'], ['Gluten', 'Dairy', 'Sesame'], 0, 'Main Course'],
    ['food-11', null, 'Banana', '118g', 118, 105, 1, 27, 0, ['Banana'], [], 0, 'Snack'],
    ['food-12', null, 'Mixed nuts', '30g', 30, 180, 5, 6, 16, ['Almonds', 'Walnuts', 'Cashews', 'Peanuts'], ['Tree Nuts', 'Peanuts'], 0, 'Snack'],
    ['food-13', null, 'Whole wheat pasta', '240g', 240, 420, 15, 76, 6, ['Whole Wheat Pasta', 'Tomato Sauce'], ['Gluten'], 0, 'Main Course'],
    ['food-14', null, 'Lentil soup', '300g', 300, 230, 14, 36, 3, ['Red Lentils', 'Carrots', 'Onions', 'Olive Oil'], [], 0, 'Soup'],
    ['food-15', null, 'Protein shake', '330ml', 330, 160, 30, 6, 2, ['Whey Protein Dairy', 'Cocoa'], ['Dairy'], 0, 'Beverage'],
    ['food-16', null, 'Chocolate cookie', '40g', 40, 190, 2, 25, 9, ['Wheat Flour', 'Butter Dairy', 'Eggs', 'Chocolate', 'Soy Lecithin'], ['Gluten', 'Dairy', 'Eggs', 'Soy'], 0, 'Dessert'],
    ['food-17', null, 'Spicy Peanut Noodle Bowl', '360g', 360, 580, 22, 64, 28, ['Crushed Peanuts (25g)', 'Peanut Oil', 'Rice Noodles', 'Bean Sprouts'], ['Peanuts'], 0, 'Asian Fusion • Main Course'],
  ];

  for (const [id, label, name, portion, grams, kcal, p, c, f, ingredients, typicalAllergens, isEstimate, mealType] of originalFoods) {
    upsertFood.run(
      id,
      label,
      name,
      portion,
      grams,
      kcal,
      p,
      c,
      f,
      JSON.stringify(ingredients),
      JSON.stringify(typicalAllergens),
      isEstimate,
      mealType
    );
  }

  // Insert all 101 Food-101 labels from Food_Lens_Model/class_names.json
  // Missing dishes from the original catalog are marked is_estimate = 1
  const insertModelDish = db.prepare(`
    INSERT INTO foods (
      id, label, name, portion, portion_grams, kcal, protein_g, carbs_g, fats_g,
      ingredients_json, typical_allergens_json, is_estimate, meal_type
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, '[]', ?, ?, ?)
    ON CONFLICT(label) DO NOTHING
  `);

  for (const dish of ALL_DISHES) {
    insertModelDish.run(
      `food101-${dish.label}`,
      dish.label,
      dish.name,
      dish.portion,
      dish.portionGrams,
      dish.calories,
      dish.proteinG,
      dish.carbsG,
      dish.fatsG,
      JSON.stringify(dish.typicalAllergens),
      dish.isEstimate ? 1 : 0,
      dish.mealType
    );
  }
}

function seedDatabase(db) {
  seedFoodsCatalog(db);

  const existingUsers = db.prepare('SELECT COUNT(*) AS count FROM users').get();
  if (existingUsers.count > 0) {
    return;
  }

  const hash = (pw) => bcrypt.hashSync(pw, 10);

  const insertUser = db.prepare(`
    INSERT INTO users (
      id, full_name, email, password_hash, role, approval_status, account_status,
      clinic_code, org, specialty, license_number, title,
      allergies_json, no_allergies, goal_title, activity_label, calorie_adjust,
      sex, height_cm, weight_kg, age, target_calories,
      protein_target_g, carbs_target_g, fats_target_g,
      clinical_note, allergy_gate, doctor_code, doctor_name
    ) VALUES (
      @id, @fullName, @email, @passwordHash, @role, @approvalStatus, @accountStatus,
      @clinicCode, @org, @specialty, @licenseNumber, @title,
      @allergiesJson, @noAllergies, @goalTitle, @activityLabel, @calorieAdjust,
      @sex, @heightCm, @weightKg, @age, @targetCalories,
      @proteinTargetG, @carbsTargetG, @fatsTargetG,
      @clinicalNote, @allergyGate, @doctorCode, @doctorName
    )
  `);

  const alexMacros = defaultMacroTargets(1850);

  const users = [
    {
      id: 'admin-001',
      fullName: 'System Admin',
      email: 'admin@foodlens.com',
      passwordHash: hash('Admin123!'),
      role: 'admin',
      approvalStatus: 'approved',
      accountStatus: 'active',
      clinicCode: null,
      org: 'FoodLens HQ',
      specialty: null,
      licenseNumber: null,
      title: 'Platform Administrator',
      allergiesJson: '[]',
      noAllergies: 1,
      goalTitle: 'Maintain weight',
      activityLabel: 'Moderate',
      calorieAdjust: 0,
      sex: 'male',
      heightCm: 175,
      weightKg: 70,
      age: 30,
      targetCalories: 2000,
      ...defaultMacroTargets(2000),
      clinicalNote: '',
      allergyGate: 0,
      doctorCode: null,
      doctorName: null,
    },
    {
      id: 'admin-002',
      fullName: 'Mahmoud Mohamed',
      email: 'mahmoud@foodlens.com',
      passwordHash: hash('mahmoud1234!'),
      role: 'admin',
      approvalStatus: 'approved',
      accountStatus: 'active',
      clinicCode: null,
      org: 'FoodLens HQ',
      specialty: null,
      licenseNumber: null,
      title: 'Lead Administrator',
      allergiesJson: '[]',
      noAllergies: 1,
      goalTitle: 'Maintain weight',
      activityLabel: 'Moderate',
      calorieAdjust: 0,
      sex: 'male',
      heightCm: 175,
      weightKg: 70,
      age: 28,
      targetCalories: 2000,
      ...defaultMacroTargets(2000),
      clinicalNote: '',
      allergyGate: 0,
      doctorCode: null,
      doctorName: null,
    },
    {
      id: 'doc-001',
      fullName: 'Dr. David Vance, MS, RD',
      email: 'doctor@foodlens.com',
      passwordHash: hash('Doctor123!'),
      role: 'doctor',
      approvalStatus: 'approved',
      accountStatus: 'active',
      clinicCode: 'DOC-8849',
      org: 'Metropolitan Clinical Nutrition & Allergy Center',
      specialty: 'Clinical Dietetics & Metabolism',
      licenseNumber: 'LIC-8849-RD',
      title: 'Verified Dietitian',
      allergiesJson: '[]',
      noAllergies: 1,
      goalTitle: 'Maintain weight',
      activityLabel: 'Moderate',
      calorieAdjust: 0,
      sex: 'male',
      heightCm: 180,
      weightKg: 76,
      age: 41,
      targetCalories: 2200,
      ...defaultMacroTargets(2200),
      clinicalNote: '',
      allergyGate: 0,
      doctorCode: null,
      doctorName: null,
    },
    {
      id: 'doc-002',
      fullName: 'Dr. David Chen, MD',
      email: 'pending.doc@foodlens.com',
      passwordHash: hash('Doctor123!'),
      role: 'doctor',
      approvalStatus: 'pending',
      accountStatus: 'active',
      clinicCode: null,
      org: 'Metropolitan Clinical Center',
      specialty: 'Clinical Nutritionist & Allergist',
      licenseNumber: 'EGY-MED-2024-88',
      title: 'Clinician Applicant',
      allergiesJson: '[]',
      noAllergies: 1,
      goalTitle: 'Maintain weight',
      activityLabel: 'Moderate',
      calorieAdjust: 0,
      sex: 'male',
      heightCm: 176,
      weightKg: 72,
      age: 37,
      targetCalories: 2100,
      ...defaultMacroTargets(2100),
      clinicalNote: '',
      allergyGate: 0,
      doctorCode: null,
      doctorName: null,
    },
    {
      id: 'user-001',
      fullName: 'Alex Johnson',
      email: 'alex@example.com',
      passwordHash: hash('NutriLover2024!'),
      role: 'user',
      approvalStatus: 'approved',
      accountStatus: 'active',
      clinicCode: null,
      org: null,
      specialty: null,
      licenseNumber: null,
      title: null,
      allergiesJson: JSON.stringify(['Peanuts', 'Tree Nuts']),
      noAllergies: 0,
      goalTitle: 'Lose weight',
      activityLabel: 'Moderate',
      calorieAdjust: 0,
      sex: 'male',
      heightCm: 178.0,
      weightKg: 74.5,
      age: 28,
      targetCalories: 1850,
      ...alexMacros,
      clinicalNote: 'Strict peanut and tree-nut exclusion active.',
      allergyGate: 1,
      doctorCode: 'DOC-8849',
      doctorName: 'Dr. David Vance, MS, RD',
    },
    {
      id: 'ML-3310',
      fullName: 'Michael Lin',
      email: 'michael.lin@example.com',
      passwordHash: hash('Patient123!'),
      role: 'user',
      approvalStatus: 'approved',
      accountStatus: 'active',
      clinicCode: null,
      org: null,
      specialty: null,
      licenseNumber: null,
      title: null,
      allergiesJson: JSON.stringify(['Shellfish', 'Shrimp', 'Oyster']),
      noAllergies: 0,
      goalTitle: 'Maintain weight',
      activityLabel: 'Moderate',
      calorieAdjust: 0,
      sex: 'male',
      heightCm: 174.0,
      weightKg: 71.0,
      age: 34,
      targetCalories: 1950,
      proteinTargetG: 140,
      carbsTargetG: 190,
      fatsTargetG: 55,
      clinicalNote: 'High allergen risk - Severe Anaphylaxis Profile',
      allergyGate: 1,
      doctorCode: 'DOC-8849',
      doctorName: 'Dr. David Vance, MS, RD',
    },
  ];

  for (const user of users) {
    insertUser.run(user);
  }

  // Seed meals for user-001 (Alex Johnson)
  const insertMeal = db.prepare(`
    INSERT INTO meals (
      id, user_id, title, meal_type, time_label, logged_date, grams, kcal,
      protein_g, carbs_g, fats_g, has_allergy_warning, matched_allergens_json
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `);

  const today = todayDateString();
  const sampleMeals = [
    ['meal-1', 'user-001', 'Oatmeal with berries', 'Breakfast', '8:15 AM · 280g', today, 280, 340, 18, 46, 9, 0, '[]'],
    ['meal-2', 'user-001', 'Grilled Salmon Salad', 'Lunch', '12:40 PM · 320g', today, 320, 420, 36, 22, 20, 0, '[]'],
    ['meal-3', 'user-001', 'Chicken rice bowl', 'Dinner', '7:10 PM · 360g', today, 360, 480, 34, 58, 10, 0, '[]'],
  ];

  for (const meal of sampleMeals) {
    insertMeal.run(...meal);
  }

  // Seed protocols for Dr. David Vance
  const insertProtocol = db.prepare(`
    INSERT INTO protocols (
      doctor_id, name, kcal, carb_pct, prot_pct, fat_pct, cat, badge, description, allergens_json, assigned_count
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `);

  insertProtocol.run(
    'doc-001',
    'High-Protein Metabolic Cut',
    1800,
    35,
    40,
    25,
    'Weight Loss',
    'Clinical',
    'Preserves lean tissue during moderate calorie deficit.',
    JSON.stringify(['Peanuts']),
    1
  );
  insertProtocol.run(
    'doc-001',
    'Balanced Glycemic Control',
    2000,
    45,
    30,
    25,
    'Diabetes',
    'Evidence-Based',
    'Low-glycemic distribution with steady macro ratios.',
    JSON.stringify([]),
    0
  );

  // Seed clinical alerts
  const insertAlert = db.prepare(`
    INSERT INTO alerts (
      id, patient_id, doctor_code, type, title, time_label, item, detail, resolved
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
  `);

  insertAlert.run(
    'alert-1',
    'ML-3310',
    'DOC-8849',
    'allergy',
    'CRITICAL: SHELLFISH CONTAMINATION FLAGGED',
    '1:15 PM',
    'Mixed Seafood Paella',
    'Flag: May contain shrimp and oyster stock\nClinical note: High allergen risk; Immediate patient contact recommended before ingestion.',
    0
  );
  insertAlert.run(
    'alert-2',
    'user-001',
    'DOC-8849',
    'allergy',
    'SEVERE ALLERGEN DETECTED IN SCAN',
    '11:05 AM',
    'Spicy Peanut Noodle Bowl',
    'Flag: May contain peanuts and peanut oil\nClinical note: Strict allergen exclusion active; verify meal before consumption.',
    0
  );
}

module.exports = { seedDatabase, seedFoodsCatalog };
