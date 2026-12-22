const express = require('express');
const { getDb } = require('../db/database');
const { authenticate, requireRole } = require('../middleware/auth');
const {
  mapAlertRow,
  mapMealRow,
  mapProtocolRow,
  safeJsonParse,
  todayDateString,
} = require('../utils/nutrition');

const router = express.Router();

router.use(authenticate, requireRole('doctor'));

/**
 * @swagger
 * tags:
 *   - name: Doctor Portal
 *     description: Clinician workflows for linked patients, targets, alerts, and dietary protocols
 */

function buildPatientSummary(db, userRow) {
  const today = todayDateString();
  const meals = db
    .prepare('SELECT * FROM meals WHERE user_id = ? AND logged_date = ? ORDER BY created_at DESC')
    .all(userRow.id, today);

  const consumed = meals.reduce((sum, m) => sum + m.kcal, 0);
  const ceiling = userRow.target_calories > 0 ? userRow.target_calories : 1850;
  const allergies = safeJsonParse(userRow.allergies_json, []);
  const hasAllergy = !userRow.no_allergies && allergies.length > 0;
  const parts = String(userRow.full_name || 'Patient').trim().split(/\s+/);
  const initials =
    parts.length >= 2
      ? `${parts[0][0]}${parts[parts.length - 1][0]}`.toUpperCase()
      : (parts[0][0] || 'P').toUpperCase();

  return {
    id: userRow.id,
    name: userRow.full_name,
    initials,
    age: userRow.age,
    sex: userRow.sex,
    plan: userRow.goal_title,
    status: meals.length === 0 ? 'No scans yet' : consumed > ceiling ? 'Over ceiling' : 'On track',
    adh: meals.length === 0 ? 0 : consumed <= ceiling ? 95 : 75,
    consumed,
    ceiling,
    protein: userRow.protein_target_g,
    carbs: userRow.carbs_target_g,
    fat: userRow.fats_target_g,
    allergy: hasAllergy,
    allergyTxt: hasAllergy ? allergies.join(', ') : 'No allergies',
    over: consumed > ceiling,
    last: meals.length === 0 ? 'No scan yet' : meals[0].title,
    note: userRow.clinical_note || (userRow.doctor_name ? `Synced with ${userRow.doctor_name}` : ''),
    gate: Boolean(userRow.allergy_gate),
  };
}

/**
 * @swagger
 * /api/doctor/patients:
 *   get:
 *     summary: List patients connected to the logged-in doctor's clinic code
 *     tags: [Doctor Portal]
 *     security:
 *       - bearerAuth: []
 *     responses:
 *       200:
 *         description: Connected patients and average adherence
 */
router.get('/patients', (req, res) => {
  const db = getDb();
  const rows = req.user.clinicCode
    ? db
        .prepare("SELECT * FROM users WHERE role = 'user' AND doctor_code = ? ORDER BY full_name ASC")
        .all(req.user.clinicCode)
    : [];

  const patients = rows.map((r) => buildPatientSummary(db, r));
  const avgAdherence =
    patients.length === 0
      ? 0
      : Math.round(patients.reduce((s, p) => s + p.adh, 0) / patients.length);

  return res.json({ clinicCode: req.user.clinicCode, avgAdherence, patients });
});

/**
 * @swagger
 * /api/doctor/patients/{patientId}:
 *   get:
 *     summary: Get a connected patient's clinical summary and recent meals
 *     tags: [Doctor Portal]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: path
 *         name: patientId
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       200:
 *         description: Patient summary and meals
 *       404:
 *         description: Patient not found under this clinic
 */
router.get('/patients/:patientId', (req, res) => {
  const db = getDb();
  const patientRow = db
    .prepare("SELECT * FROM users WHERE id = ? AND role = 'user' AND doctor_code = ?")
    .get(req.params.patientId, req.user.clinicCode);

  if (!patientRow) {
    return res.status(404).json({ error: 'Patient not found or not linked to your clinic' });
  }

  const meals = db
    .prepare('SELECT * FROM meals WHERE user_id = ? ORDER BY created_at DESC LIMIT 30')
    .all(patientRow.id)
    .map(mapMealRow);

  return res.json({
    patient: buildPatientSummary(db, patientRow),
    recentMeals: meals,
  });
});

/**
 * @swagger
 * /api/doctor/patients/{patientId}/targets:
 *   put:
 *     summary: Publish updated calorie ceiling, macro targets, clinical note, and allergy gate
 *     tags: [Doctor Portal]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: path
 *         name: patientId
 *         required: true
 *         schema:
 *           type: string
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [ceiling, protein, carbs, fat]
 *             properties:
 *               ceiling:
 *                 type: integer
 *                 example: 1800
 *               protein:
 *                 type: integer
 *                 example: 145
 *               carbs:
 *                 type: integer
 *                 example: 180
 *               fat:
 *                 type: integer
 *                 example: 55
 *               note:
 *                 type: string
 *                 example: Maintain high protein intake
 *               gate:
 *                 type: boolean
 *                 example: true
 *     responses:
 *       200:
 *         description: Targets published to patient
 */
router.put('/patients/:patientId/targets', (req, res) => {
  const db = getDb();
  const patientRow = db
    .prepare("SELECT * FROM users WHERE id = ? AND role = 'user' AND doctor_code = ?")
    .get(req.params.patientId, req.user.clinicCode);

  if (!patientRow) {
    return res.status(404).json({ error: 'Patient not found or not linked to your clinic' });
  }

  const { ceiling, protein, carbs, fat, note = '', gate = false } = req.body || {};
  if (ceiling === undefined || protein === undefined || carbs === undefined || fat === undefined) {
    return res.status(400).json({ error: 'ceiling, protein, carbs, and fat are required' });
  }

  db.prepare(`
    UPDATE users
    SET target_calories = ?,
        protein_target_g = ?,
        carbs_target_g = ?,
        fats_target_g = ?,
        clinical_note = ?,
        allergy_gate = ?,
        updated_at = datetime('now')
    WHERE id = ?
  `).run(
    Math.round(Number(ceiling)),
    Math.round(Number(protein)),
    Math.round(Number(carbs)),
    Math.round(Number(fat)),
    String(note),
    gate ? 1 : 0,
    patientRow.id
  );

  const updated = db.prepare('SELECT * FROM users WHERE id = ?').get(patientRow.id);
  return res.json({ patient: buildPatientSummary(db, updated) });
});

/**
 * @swagger
 * /api/doctor/alerts:
 *   get:
 *     summary: Fetch clinical alerts for the doctor's linked patients
 *     tags: [Doctor Portal]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: query
 *         name: status
 *         schema:
 *           type: string
 *           enum: [open, resolved, all]
 *           default: open
 *       - in: query
 *         name: type
 *         schema:
 *           type: string
 *           enum: [all, allergy, calorie]
 *           default: all
 *     responses:
 *       200:
 *         description: Clinical alerts list
 */
router.get('/alerts', (req, res) => {
  const db = getDb();
  const status = String(req.query.status || 'open').toLowerCase();
  const type = String(req.query.type || 'all').toLowerCase();

  const clauses = ['a.doctor_code = ?'];
  const params = [req.user.clinicCode];

  if (status === 'open') clauses.push('a.resolved = 0');
  if (status === 'resolved') clauses.push('a.resolved = 1');
  if (type === 'allergy' || type === 'calorie') {
    clauses.push('a.type = ?');
    params.push(type);
  }

  const rows = db
    .prepare(`
      SELECT a.*, u.full_name AS patient_name
      FROM alerts a
      LEFT JOIN users u ON u.id = a.patient_id
      WHERE ${clauses.join(' AND ')}
      ORDER BY a.created_at DESC
    `)
    .all(...params);

  return res.json({ alerts: rows.map(mapAlertRow) });
});

/**
 * @swagger
 * /api/doctor/alerts/{alertId}/resolve:
 *   patch:
 *     summary: Resolve a clinical alert
 *     tags: [Doctor Portal]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: path
 *         name: alertId
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       200:
 *         description: Alert marked as resolved
 */
router.patch('/alerts/:alertId/resolve', (req, res) => {
  const db = getDb();
  const result = db
    .prepare(
      `UPDATE alerts
       SET resolved = 1, resolved_at = datetime('now')
       WHERE id = ? AND doctor_code = ?`
    )
    .run(req.params.alertId, req.user.clinicCode);

  if (result.changes === 0) {
    return res.status(404).json({ error: 'Alert not found for this clinic' });
  }

  const updated = db.prepare('SELECT * FROM alerts WHERE id = ?').get(req.params.alertId);
  return res.json({ alert: mapAlertRow(updated) });
});

/**
 * @swagger
 * /api/doctor/protocols:
 *   get:
 *     summary: List dietary protocols created by this doctor
 *     tags: [Doctor Portal]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: query
 *         name: cat
 *         schema:
 *           type: string
 *           example: all
 *     responses:
 *       200:
 *         description: Dietary protocols
 */
router.get('/protocols', (req, res) => {
  const db = getDb();
  const cat = String(req.query.cat || 'all');
  const rows =
    cat === 'all'
      ? db
          .prepare('SELECT * FROM protocols WHERE doctor_id = ? ORDER BY id DESC')
          .all(req.user.id)
      : db
          .prepare('SELECT * FROM protocols WHERE doctor_id = ? AND cat = ? ORDER BY id DESC')
          .all(req.user.id, cat);

  return res.json({ protocols: rows.map(mapProtocolRow) });
});

/**
 * @swagger
 * /api/doctor/protocols:
 *   post:
 *     summary: Create a new dietary protocol template
 *     tags: [Doctor Portal]
 *     security:
 *       - bearerAuth: []
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [name, kcal, carb, prot, fat, cat]
 *             properties:
 *               name:
 *                 type: string
 *                 example: Lean Cut Protocol
 *               kcal:
 *                 type: integer
 *                 example: 1800
 *               carb:
 *                 type: integer
 *                 example: 40
 *               prot:
 *                 type: integer
 *                 example: 35
 *               fat:
 *                 type: integer
 *                 example: 25
 *               cat:
 *                 type: string
 *                 example: Weight Loss
 *               badge:
 *                 type: string
 *                 example: Clinical
 *               desc:
 *                 type: string
 *                 example: High protein deficit template
 *               allergens:
 *                 type: array
 *                 items:
 *                   type: string
 *     responses:
 *       201:
 *         description: Protocol created
 */
router.post('/protocols', (req, res) => {
  const {
    name,
    kcal,
    carb,
    prot,
    fat,
    cat,
    badge = 'Clinical',
    desc = '',
    allergens = [],
  } = req.body || {};

  if (!name || kcal === undefined || carb === undefined || prot === undefined || fat === undefined || !cat) {
    return res.status(400).json({
      error: 'name, kcal, carb, prot, fat, and cat are required',
    });
  }

  const db = getDb();
  const info = db
    .prepare(`
      INSERT INTO protocols (
        doctor_id, name, kcal, carb_pct, prot_pct, fat_pct, cat, badge, description, allergens_json
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    `)
    .run(
      req.user.id,
      String(name).trim(),
      Math.round(Number(kcal)),
      Math.round(Number(carb)),
      Math.round(Number(prot)),
      Math.round(Number(fat)),
      String(cat).trim(),
      String(badge).trim(),
      String(desc).trim(),
      JSON.stringify(Array.isArray(allergens) ? allergens.map(String) : [])
    );

  const created = db.prepare('SELECT * FROM protocols WHERE id = ?').get(info.lastInsertRowid);
  return res.status(201).json({ protocol: mapProtocolRow(created) });
});

/**
 * @swagger
 * /api/doctor/protocols/{id}:
 *   delete:
 *     summary: Delete a dietary protocol
 *     tags: [Doctor Portal]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: integer
 *     responses:
 *       200:
 *         description: Protocol deleted
 */
router.delete('/protocols/:id', (req, res) => {
  const db = getDb();
  const result = db
    .prepare('DELETE FROM protocols WHERE id = ? AND doctor_id = ?')
    .run(Number(req.params.id), req.user.id);

  if (result.changes === 0) {
    return res.status(404).json({ error: 'Protocol not found' });
  }
  return res.json({ deleted: true, id: Number(req.params.id) });
});

/**
 * @swagger
 * /api/doctor/protocols/{id}/assign:
 *   post:
 *     summary: Assign a dietary protocol to a linked patient and update their macro targets
 *     tags: [Doctor Portal]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: integer
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [patientId]
 *             properties:
 *               patientId:
 *                 type: string
 *                 example: user-001
 *     responses:
 *       200:
 *         description: Protocol assigned to patient
 */
router.post('/protocols/:id/assign', (req, res) => {
  const db = getDb();
  const protocolId = Number(req.params.id);
  const patientId = String(req.body?.patientId || '').trim();

  const protocol = db
    .prepare('SELECT * FROM protocols WHERE id = ? AND doctor_id = ?')
    .get(protocolId, req.user.id);
  if (!protocol) {
    return res.status(404).json({ error: 'Protocol not found' });
  }

  const patient = db
    .prepare("SELECT * FROM users WHERE id = ? AND role = 'user' AND doctor_code = ?")
    .get(patientId, req.user.clinicCode);
  if (!patient) {
    return res.status(404).json({ error: 'Patient not found or not linked to your clinic' });
  }

  const proteinG = Math.round((protocol.kcal * (protocol.prot_pct / 100)) / 4);
  const carbsG = Math.round((protocol.kcal * (protocol.carb_pct / 100)) / 4);
  const fatsG = Math.round((protocol.kcal * (protocol.fat_pct / 100)) / 9);

  db.prepare(`
    INSERT INTO protocol_assignments (protocol_id, patient_id, doctor_id)
    VALUES (?, ?, ?)
  `).run(protocolId, patientId, req.user.id);

  db.prepare('UPDATE protocols SET assigned_count = assigned_count + 1 WHERE id = ?').run(protocolId);

  db.prepare(`
    UPDATE users
    SET target_calories = ?, protein_target_g = ?, carbs_target_g = ?, fats_target_g = ?,
        clinical_note = ?, updated_at = datetime('now')
    WHERE id = ?
  `).run(
    protocol.kcal,
    proteinG,
    carbsG,
    fatsG,
    `Assigned protocol: ${protocol.name}`,
    patientId
  );

  const updatedProtocol = db.prepare('SELECT * FROM protocols WHERE id = ?').get(protocolId);
  return res.json({
    assigned: true,
    protocol: mapProtocolRow(updatedProtocol),
    patientId,
  });
});

module.exports = router;
