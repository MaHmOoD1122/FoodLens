const express = require('express');
const { getDb } = require('../db/database');
const { authenticate } = require('../middleware/auth');
const {
  formatTimeLabel,
  mapMealRow,
  safeJsonParse,
  todayDateString,
} = require('../utils/nutrition');

const router = express.Router();

/**
 * @swagger
 * tags:
 *   - name: Meals & Analytics
 *     description: Food search catalog, daily meal diary logging, and nutrition statistics
 */

/**
 * @swagger
 * /api/meals/foods:
 *   get:
 *     summary: Search the food catalog
 *     tags: [Meals & Analytics]
 *     parameters:
 *       - in: query
 *         name: q
 *         schema:
 *           type: string
 *         description: Search term (e.g. salmon, oats, pizza)
 *     responses:
 *       200:
 *         description: Matching food items
 */
router.get('/foods', (req, res) => {
  const q = String(req.query.q || '').trim().toLowerCase();
  const db = getDb();
  const rows = q
    ? db
        .prepare('SELECT * FROM foods WHERE lower(name) LIKE ? OR lower(COALESCE(label, \'\')) LIKE ? OR lower(ingredients_json) LIKE ? ORDER BY name ASC')
        .all(`%${q}%`, `%${q}%`, `%${q}%`)
    : db.prepare('SELECT * FROM foods ORDER BY name ASC').all();

  const foods = rows.map((row) => ({
    id: row.id,
    label: row.label || null,
    name: row.name,
    portion: row.portion,
    portionGrams: row.portion_grams,
    kcal: row.kcal,
    proteinG: row.protein_g,
    carbsG: row.carbs_g,
    fatsG: row.fats_g,
    ingredients: safeJsonParse(row.ingredients_json, []),
    typicalAllergens: safeJsonParse(row.typical_allergens_json, []),
    isEstimate: Boolean(row.is_estimate),
    mealType: row.meal_type,
  }));

  return res.json({ foods });
});

/**
 * @swagger
 * /api/meals:
 *   get:
 *     summary: Get logged meals and daily nutrition totals for the authenticated user
 *     tags: [Meals & Analytics]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: query
 *         name: date
 *         schema:
 *           type: string
 *           example: "2026-12-22"
 *         description: Optional YYYY-MM-DD filter (defaults to today; pass 'all' for full history)
 *     responses:
 *       200:
 *         description: Meals list and macro summary
 */
router.get('/', authenticate, (req, res) => {
  const db = getDb();
  const dateParam = req.query.date ? String(req.query.date).trim() : todayDateString();

  const rows =
    dateParam === 'all'
      ? db.prepare('SELECT * FROM meals WHERE user_id = ? ORDER BY created_at DESC').all(req.user.id)
      : db
          .prepare('SELECT * FROM meals WHERE user_id = ? AND logged_date = ? ORDER BY created_at DESC')
          .all(req.user.id, dateParam);

  const meals = rows.map(mapMealRow);
  const totalKcal = meals.reduce((sum, m) => sum + m.kcal, 0);
  const totalProteinG = meals.reduce((sum, m) => sum + m.proteinG, 0);
  const totalCarbsG = meals.reduce((sum, m) => sum + m.carbsG, 0);
  const totalFatsG = meals.reduce((sum, m) => sum + m.fatsG, 0);

  return res.json({
    date: dateParam,
    summary: {
      totalKcal,
      targetCalories: req.user.targetCalories,
      remainingCalories: req.user.targetCalories - totalKcal,
      proteinG: totalProteinG,
      carbsG: totalCarbsG,
      fatsG: totalFatsG,
      proteinTargetG: req.user.proteinTargetG,
      carbsTargetG: req.user.carbsTargetG,
      fatsTargetG: req.user.fatsTargetG,
    },
    meals,
  });
});

/**
 * @swagger
 * /api/meals:
 *   post:
 *     summary: Log a meal into the user's diary
 *     tags: [Meals & Analytics]
 *     security:
 *       - bearerAuth: []
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [title, kcal]
 *             properties:
 *               title:
 *                 type: string
 *                 example: Grilled Salmon Salad
 *               mealType:
 *                 type: string
 *                 example: Lunch
 *               grams:
 *                 type: integer
 *                 example: 320
 *               kcal:
 *                 type: integer
 *                 example: 420
 *               proteinG:
 *                 type: integer
 *                 example: 35
 *               carbsG:
 *                 type: integer
 *                 example: 12
 *               fatsG:
 *                 type: integer
 *                 example: 24
 *               hasAllergyWarning:
 *                 type: boolean
 *                 example: false
 *               matchedAllergens:
 *                 type: array
 *                 items:
 *                   type: string
 *               imagePath:
 *                 type: string
 *               scanId:
 *                 type: string
 *               loggedDate:
 *                 type: string
 *                 example: "2026-12-22"
 *     responses:
 *       201:
 *         description: Meal logged
 */
router.post('/', authenticate, (req, res) => {
  const {
    title,
    mealType = 'Meal',
    grams = 250,
    kcal,
    proteinG = 0,
    carbsG = 0,
    fatsG = 0,
    hasAllergyWarning = false,
    matchedAllergens = [],
    imagePath = null,
    scanId = null,
    loggedDate,
  } = req.body || {};

  if (!title || kcal === undefined) {
    return res.status(400).json({ error: 'title and kcal are required' });
  }

  const db = getDb();
  const id = `meal-${Date.now()}-${Math.round(Math.random() * 1000)}`;
  const dateStr = loggedDate ? String(loggedDate).slice(0, 10) : todayDateString();
  const portionGrams = Math.round(Number(grams));
  const timeLabel = formatTimeLabel(portionGrams);

  db.prepare(`
    INSERT INTO meals (
      id, user_id, title, meal_type, time_label, logged_date, grams, kcal,
      protein_g, carbs_g, fats_g, has_allergy_warning, matched_allergens_json, image_path, scan_id
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    id,
    req.user.id,
    String(title).trim(),
    String(mealType),
    timeLabel,
    dateStr,
    portionGrams,
    Math.round(Number(kcal)),
    Math.round(Number(proteinG)),
    Math.round(Number(carbsG)),
    Math.round(Number(fatsG)),
    hasAllergyWarning ? 1 : 0,
    JSON.stringify(Array.isArray(matchedAllergens) ? matchedAllergens : []),
    imagePath,
    scanId
  );

  // Trigger doctor calorie surplus alert if user exceeds daily target
  const totalTodayRow = db
    .prepare('SELECT COALESCE(SUM(kcal), 0) AS total FROM meals WHERE user_id = ? AND logged_date = ?')
    .get(req.user.id, dateStr);
  const totalToday = totalTodayRow.total;

  if (req.user.doctorCode && totalToday > req.user.targetCalories) {
    const existingCalAlert = db
      .prepare(
        `SELECT id FROM alerts
         WHERE patient_id = ? AND type = 'calorie' AND resolved = 0 AND date(created_at) = date('now')`
      )
      .get(req.user.id);

    if (!existingCalAlert) {
      const surplus = totalToday - req.user.targetCalories;
      db.prepare(`
        INSERT INTO alerts (
          id, patient_id, doctor_code, type, title, time_label, item, detail, resolved
        ) VALUES (?, ?, ?, 'calorie', ?, ?, ?, ?, 0)
      `).run(
        `alert-${Date.now()}`,
        req.user.id,
        req.user.doctorCode,
        'Calorie Surplus Limit Exceeded',
        'Today',
        String(title).trim(),
        `Exceeded prescribed daily ceiling by +${surplus} kcal (Total: ${totalToday} / ${req.user.targetCalories} target).`
      );
    }
  }

  const created = mapMealRow(db.prepare('SELECT * FROM meals WHERE id = ?').get(id));
  return res.status(201).json({ meal: created, totalTodayKcal: totalToday });
});

/**
 * @swagger
 * /api/meals/{id}:
 *   delete:
 *     summary: Delete a logged meal from the user's diary
 *     tags: [Meals & Analytics]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       200:
 *         description: Meal deleted
 *       404:
 *         description: Meal not found
 */
router.delete('/:id', authenticate, (req, res) => {
  const db = getDb();
  const result = db
    .prepare('DELETE FROM meals WHERE id = ? AND user_id = ?')
    .run(req.params.id, req.user.id);

  if (result.changes === 0) {
    return res.status(404).json({ error: 'Meal not found' });
  }
  return res.json({ deleted: true, id: req.params.id });
});

/**
 * @swagger
 * /api/meals/stats:
 *   get:
 *     summary: Get nutrition analytics series and macro averages
 *     tags: [Meals & Analytics]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: query
 *         name: range
 *         schema:
 *           type: string
 *           enum: [week, month, year]
 *           default: week
 *     responses:
 *       200:
 *         description: Analytics summary and chart series
 */
router.get('/stats', authenticate, (req, res) => {
  const range = String(req.query.range || 'week').toLowerCase();
  const days = range === 'year' ? 365 : range === 'month' ? 30 : 7;

  const db = getDb();
  const rows = db
    .prepare(`
      SELECT logged_date,
             SUM(kcal) AS kcal,
             SUM(protein_g) AS protein_g,
             SUM(carbs_g) AS carbs_g,
             SUM(fats_g) AS fats_g
      FROM meals
      WHERE user_id = ? AND logged_date >= date('now', ?)
      GROUP BY logged_date
      ORDER BY logged_date ASC
    `)
    .all(req.user.id, `-${days - 1} days`);

  const activeDays = rows.length || 1;
  const totalKcal = rows.reduce((s, r) => s + r.kcal, 0);
  const dailyAverage = Math.round(totalKcal / activeDays);

  return res.json({
    range,
    dailyAverage,
    targetCalories: req.user.targetCalories,
    deltaVsTarget: dailyAverage - req.user.targetCalories,
    macroAverages: {
      proteinG: Math.round(rows.reduce((s, r) => s + r.protein_g, 0) / activeDays),
      carbsG: Math.round(rows.reduce((s, r) => s + r.carbs_g, 0) / activeDays),
      fatsG: Math.round(rows.reduce((s, r) => s + r.fats_g, 0) / activeDays),
    },
    series: rows.map((r) => ({
      date: r.logged_date,
      kcal: r.kcal,
      proteinG: r.protein_g,
      carbsG: r.carbs_g,
      fatsG: r.fats_g,
    })),
  });
});

module.exports = router;
