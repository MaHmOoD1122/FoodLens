const express = require('express');
const bcrypt = require('bcryptjs');
const { getDb } = require('../db/database');
const { authenticate, signToken } = require('../middleware/auth');
const {
  computeTargetCalories,
  defaultMacroTargets,
  mapUserRow,
} = require('../utils/nutrition');

const router = express.Router();

/**
 * @swagger
 * tags:
 *   - name: Auth
 *     description: Authentication, onboarding registration, and session endpoints
 */

/**
 * @swagger
 * /api/auth/check-email:
 *   get:
 *     summary: Check if an email address is available
 *     tags: [Auth]
 *     parameters:
 *       - in: query
 *         name: email
 *         required: true
 *         schema:
 *           type: string
 *           example: alex@example.com
 *     responses:
 *       200:
 *         description: Availability status
 */
router.get('/check-email', (req, res) => {
  const email = String(req.query.email || '').trim().toLowerCase();
  if (!email) {
    return res.status(400).json({ error: 'email query parameter is required' });
  }
  const db = getDb();
  const existing = db.prepare('SELECT id FROM users WHERE lower(email) = ?').get(email);
  return res.json({ email, taken: Boolean(existing), available: !existing });
});

/**
 * @swagger
 * /api/auth/register:
 *   post:
 *     summary: Register a new client/patient with onboarding profile
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [fullName, email, password]
 *             properties:
 *               fullName:
 *                 type: string
 *                 example: Sara Ahmed
 *               email:
 *                 type: string
 *                 example: sara@example.com
 *               password:
 *                 type: string
 *                 example: Secret123!
 *               allergies:
 *                 type: array
 *                 items:
 *                   type: string
 *                 example: ["Peanuts", "Dairy"]
 *               noAllergies:
 *                 type: boolean
 *                 example: false
 *               goalTitle:
 *                 type: string
 *                 example: Lose weight
 *               activityLabel:
 *                 type: string
 *                 example: Moderate
 *               calorieAdjust:
 *                 type: integer
 *                 example: 0
 *               sex:
 *                 type: string
 *                 enum: [male, female, neutral]
 *                 example: female
 *               heightCm:
 *                 type: number
 *                 example: 165
 *               weightKg:
 *                 type: number
 *                 example: 62
 *               age:
 *                 type: integer
 *                 example: 24
 *               doctorCode:
 *                 type: string
 *                 example: DOC-8849
 *     responses:
 *       201:
 *         description: Registered successfully
 *       409:
 *         description: Email already registered
 */
router.post('/register', (req, res) => {
  const {
    fullName,
    email,
    password,
    allergies = [],
    noAllergies,
    goalTitle = 'Maintain weight',
    activityLabel = 'Moderate',
    calorieAdjust = 0,
    sex = 'male',
    heightCm = 175,
    weightKg = 70,
    age = 25,
    targetCalories,
    doctorCode,
  } = req.body || {};

  const normalizedEmail = String(email || '').trim().toLowerCase();
  if (!normalizedEmail || !password || String(password).length < 6) {
    return res.status(400).json({
      error: 'Valid email and password (min 6 characters) are required',
    });
  }

  const db = getDb();
  const existing = db.prepare('SELECT id FROM users WHERE lower(email) = ?').get(normalizedEmail);
  if (existing) {
    return res.status(409).json({ error: 'Email is already registered' });
  }

  let resolvedDoctorCode = null;
  let resolvedDoctorName = null;
  if (doctorCode && String(doctorCode).trim()) {
    const code = String(doctorCode).trim().toUpperCase();
    const doc = db
      .prepare(
        `SELECT clinic_code, full_name FROM users
         WHERE role = 'doctor' AND approval_status = 'approved' AND account_status = 'active' AND upper(clinic_code) = ?`
      )
      .get(code);
    if (!doc) {
      return res.status(404).json({ error: `Clinic code '${code}' was not found or is not active` });
    }
    resolvedDoctorCode = doc.clinic_code;
    resolvedDoctorName = doc.full_name;
  }

  const cleanAllergies = Array.isArray(allergies)
    ? allergies.map((a) => String(a).trim()).filter(Boolean)
    : [];
  const effectiveNoAllergies =
    typeof noAllergies === 'boolean' ? noAllergies : cleanAllergies.length === 0;

  const computedCalories =
    Number.isFinite(Number(targetCalories)) && Number(targetCalories) > 0
      ? Math.round(Number(targetCalories))
      : computeTargetCalories({
          sex,
          weightKg,
          heightCm,
          age,
          activityLabel,
          goalTitle,
          calorieAdjust,
        });

  const macros = defaultMacroTargets(computedCalories);
  const id = `user-${Date.now()}`;
  const passwordHash = bcrypt.hashSync(String(password), 10);

  db.prepare(`
    INSERT INTO users (
      id, full_name, email, password_hash, role, approval_status, account_status,
      allergies_json, no_allergies, goal_title, activity_label, calorie_adjust,
      sex, height_cm, weight_kg, age, target_calories,
      protein_target_g, carbs_target_g, fats_target_g,
      allergy_gate, doctor_code, doctor_name
    ) VALUES (?, ?, ?, ?, 'user', 'approved', 'active', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    id,
    String(fullName || 'User').trim() || 'User',
    normalizedEmail,
    passwordHash,
    JSON.stringify(cleanAllergies),
    effectiveNoAllergies ? 1 : 0,
    goalTitle,
    activityLabel,
    Math.round(Number(calorieAdjust || 0)),
    sex,
    Number(heightCm),
    Number(weightKg),
    Math.round(Number(age)),
    computedCalories,
    macros.proteinTargetG,
    macros.carbsTargetG,
    macros.fatsTargetG,
    cleanAllergies.length > 0 ? 1 : 0,
    resolvedDoctorCode,
    resolvedDoctorName
  );

  const created = mapUserRow(db.prepare('SELECT * FROM users WHERE id = ?').get(id));
  const token = signToken(created);
  return res.status(201).json({ token, user: created });
});

/**
 * @swagger
 * /api/auth/register-doctor:
 *   post:
 *     summary: Register a doctor/clinician account (starts in pending approval status)
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [fullName, email, password, specialty, org, licenseNumber]
 *             properties:
 *               fullName:
 *                 type: string
 *                 example: Dr. Nadia Hassan, MD
 *               email:
 *                 type: string
 *                 example: nadia@clinic.com
 *               password:
 *                 type: string
 *                 example: Doctor123!
 *               specialty:
 *                 type: string
 *                 example: Clinical Nutrition
 *               org:
 *                 type: string
 *                 example: Cairo Wellness Center
 *               licenseNumber:
 *                 type: string
 *                 example: EGY-MED-9921
 *     responses:
 *       201:
 *         description: Clinician registration submitted for admin approval
 *       409:
 *         description: Email already registered
 */
router.post('/register-doctor', (req, res) => {
  const { fullName, email, password, specialty, org, licenseNumber } = req.body || {};
  const normalizedEmail = String(email || '').trim().toLowerCase();

  if (!fullName || !normalizedEmail || !password || !specialty || !org || !licenseNumber) {
    return res.status(400).json({
      error: 'fullName, email, password, specialty, org, and licenseNumber are required',
    });
  }

  const db = getDb();
  const existing = db.prepare('SELECT id FROM users WHERE lower(email) = ?').get(normalizedEmail);
  if (existing) {
    return res.status(409).json({ error: 'Email is already registered' });
  }

  const id = `doc-${Date.now()}`;
  const passwordHash = bcrypt.hashSync(String(password), 10);

  db.prepare(`
    INSERT INTO users (
      id, full_name, email, password_hash, role, approval_status, account_status,
      specialty, org, license_number, title
    ) VALUES (?, ?, ?, ?, 'doctor', 'pending', 'active', ?, ?, ?, ?)
  `).run(
    id,
    String(fullName).trim(),
    normalizedEmail,
    passwordHash,
    String(specialty).trim(),
    String(org).trim(),
    String(licenseNumber).trim().toUpperCase(),
    'Clinician Applicant'
  );

  const created = mapUserRow(db.prepare('SELECT * FROM users WHERE id = ?').get(id));
  const token = signToken(created);
  return res.status(201).json({ token, user: created });
});

/**
 * @swagger
 * /api/auth/login:
 *   post:
 *     summary: Login with email and password (User, Doctor, or Admin)
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [email, password]
 *             properties:
 *               email:
 *                 type: string
 *                 example: alex@example.com
 *               password:
 *                 type: string
 *                 example: NutriLover2024!
 *     responses:
 *       200:
 *         description: Authenticated successfully
 *       401:
 *         description: Invalid email or password
 *       403:
 *         description: Account suspended
 */
router.post('/login', (req, res) => {
  const { email, password } = req.body || {};
  const normalizedEmail = String(email || '').trim().toLowerCase();
  if (!normalizedEmail || !password) {
    return res.status(400).json({ error: 'email and password are required' });
  }

  const db = getDb();
  const row = db.prepare('SELECT * FROM users WHERE lower(email) = ?').get(normalizedEmail);
  if (!row || !bcrypt.compareSync(String(password), row.password_hash)) {
    return res.status(401).json({ error: 'Invalid email or password' });
  }

  if (row.account_status === 'suspended') {
    return res.status(403).json({ error: 'Account is suspended. Contact support.' });
  }

  const user = mapUserRow(row);
  const token = signToken(user);
  return res.json({ token, user });
});

/**
 * @swagger
 * /api/auth/me:
 *   get:
 *     summary: Get the currently authenticated user's profile
 *     tags: [Auth]
 *     security:
 *       - bearerAuth: []
 *     responses:
 *       200:
 *         description: Current user profile
 *       401:
 *         description: Unauthorized
 */
router.get('/me', authenticate, (req, res) => {
  return res.json({ user: req.user });
});

module.exports = router;
