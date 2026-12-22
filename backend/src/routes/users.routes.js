const express = require('express');
const { getDb } = require('../db/database');
const { authenticate } = require('../middleware/auth');
const {
  computeTargetCalories,
  defaultMacroTargets,
  mapUserRow,
} = require('../utils/nutrition');

const router = express.Router();

/**
 * @swagger
 * tags:
 *   - name: Users
 *     description: Patient profile, allergies, goals, and doctor clinic linking
 */

/**
 * @swagger
 * /api/users/profile:
 *   get:
 *     summary: Get authenticated user's profile
 *     tags: [Users]
 *     security:
 *       - bearerAuth: []
 *     responses:
 *       200:
 *         description: User profile
 */
router.get('/profile', authenticate, (req, res) => {
  return res.json({ user: req.user });
});

/**
 * @swagger
 * /api/users/profile:
 *   put:
 *     summary: Update profile, allergies, body metrics, or calorie goal
 *     tags: [Users]
 *     security:
 *       - bearerAuth: []
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               fullName:
 *                 type: string
 *               allergies:
 *                 type: array
 *                 items:
 *                   type: string
 *                 example: ["Peanuts", "Shellfish"]
 *               noAllergies:
 *                 type: boolean
 *               goalTitle:
 *                 type: string
 *                 example: Lose weight
 *               activityLabel:
 *                 type: string
 *                 example: Moderate
 *               calorieAdjust:
 *                 type: integer
 *               sex:
 *                 type: string
 *                 enum: [male, female, neutral]
 *               heightCm:
 *                 type: number
 *               weightKg:
 *                 type: number
 *               age:
 *                 type: integer
 *               targetCalories:
 *                 type: integer
 *     responses:
 *       200:
 *         description: Updated profile
 */
router.put('/profile', authenticate, (req, res) => {
  const db = getDb();
  const current = req.user;
  const body = req.body || {};

  const fullName = body.fullName !== undefined ? String(body.fullName).trim() : current.fullName;
  const allergies = Array.isArray(body.allergies)
    ? body.allergies.map((a) => String(a).trim()).filter(Boolean)
    : current.allergies;
  const noAllergies =
    body.noAllergies !== undefined
      ? Boolean(body.noAllergies)
      : allergies.length === 0;
  const goalTitle = body.goalTitle ?? current.goalTitle;
  const activityLabel = body.activityLabel ?? current.activityLabel;
  const calorieAdjust =
    body.calorieAdjust !== undefined ? Math.round(Number(body.calorieAdjust)) : current.calorieAdjust;
  const sex = body.sex ?? current.sex;
  const heightCm = body.heightCm !== undefined ? Number(body.heightCm) : current.heightCm;
  const weightKg = body.weightKg !== undefined ? Number(body.weightKg) : current.weightKg;
  const age = body.age !== undefined ? Math.round(Number(body.age)) : current.age;

  const targetCalories =
    body.targetCalories !== undefined && Number(body.targetCalories) > 0
      ? Math.round(Number(body.targetCalories))
      : computeTargetCalories({
          sex,
          weightKg,
          heightCm,
          age,
          activityLabel,
          goalTitle,
          calorieAdjust,
        });

  const macros = defaultMacroTargets(targetCalories);

  db.prepare(`
    UPDATE users
    SET full_name = ?,
        allergies_json = ?,
        no_allergies = ?,
        goal_title = ?,
        activity_label = ?,
        calorie_adjust = ?,
        sex = ?,
        height_cm = ?,
        weight_kg = ?,
        age = ?,
        target_calories = ?,
        protein_target_g = ?,
        carbs_target_g = ?,
        fats_target_g = ?,
        updated_at = datetime('now')
    WHERE id = ?
  `).run(
    fullName || current.fullName,
    JSON.stringify(allergies),
    noAllergies ? 1 : 0,
    goalTitle,
    activityLabel,
    calorieAdjust,
    sex,
    heightCm,
    weightKg,
    age,
    targetCalories,
    macros.proteinTargetG,
    macros.carbsTargetG,
    macros.fatsTargetG,
    current.id
  );

  const updated = mapUserRow(db.prepare('SELECT * FROM users WHERE id = ?').get(current.id));
  return res.json({ user: updated });
});

/**
 * @swagger
 * /api/users/clinics/lookup:
 *   get:
 *     summary: Lookup an approved doctor/clinic by clinic enrollment code
 *     tags: [Users]
 *     parameters:
 *       - in: query
 *         name: code
 *         required: true
 *         schema:
 *           type: string
 *           example: DOC-8849
 *     responses:
 *       200:
 *         description: Doctor clinic found
 *       404:
 *         description: Clinic code not found
 */
router.get('/clinics/lookup', (req, res) => {
  const code = String(req.query.code || '').trim().toUpperCase();
  if (!code) {
    return res.status(400).json({ error: 'code query parameter is required' });
  }

  const db = getDb();
  const doc = db
    .prepare(
      `SELECT id, full_name, org, title, clinic_code, specialty, license_number, approval_status, account_status
       FROM users
       WHERE role = 'doctor' AND approval_status = 'approved' AND account_status = 'active' AND upper(clinic_code) = ?`
    )
    .get(code);

  if (!doc) {
    return res.status(404).json({ error: `No active clinic found for code '${code}'` });
  }

  return res.json({
    doctor: {
      id: doc.id,
      name: doc.full_name,
      org: doc.org,
      title: doc.title || 'Verified Dietitian',
      code: doc.clinic_code,
      specialty: doc.specialty,
      licenseNumber: doc.license_number,
      approvalStatus: doc.approval_status,
      accountStatus: doc.account_status,
    },
  });
});

/**
 * @swagger
 * /api/users/connect-doctor:
 *   post:
 *     summary: Connect or disconnect the current patient to a verified doctor by clinic code
 *     tags: [Users]
 *     security:
 *       - bearerAuth: []
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               doctorCode:
 *                 type: string
 *                 nullable: true
 *                 example: DOC-8849
 *     responses:
 *       200:
 *         description: Doctor link updated
 *       404:
 *         description: Clinic code not found
 */
router.post('/connect-doctor', authenticate, (req, res) => {
  const db = getDb();
  const rawCode = req.body?.doctorCode;

  if (!rawCode || !String(rawCode).trim()) {
    db.prepare(
      "UPDATE users SET doctor_code = NULL, doctor_name = NULL, updated_at = datetime('now') WHERE id = ?"
    ).run(req.user.id);
    const updated = mapUserRow(db.prepare('SELECT * FROM users WHERE id = ?').get(req.user.id));
    return res.json({ user: updated });
  }

  const code = String(rawCode).trim().toUpperCase();
  const doc = db
    .prepare(
      `SELECT clinic_code, full_name FROM users
       WHERE role = 'doctor' AND approval_status = 'approved' AND account_status = 'active' AND upper(clinic_code) = ?`
    )
    .get(code);

  if (!doc) {
    return res.status(404).json({ error: `No active clinic found for code '${code}'` });
  }

  db.prepare(
    "UPDATE users SET doctor_code = ?, doctor_name = ?, updated_at = datetime('now') WHERE id = ?"
  ).run(doc.clinic_code, doc.full_name, req.user.id);

  const updated = mapUserRow(db.prepare('SELECT * FROM users WHERE id = ?').get(req.user.id));
  return res.json({ user: updated });
});

module.exports = router;
