const express = require('express');
const { getDb } = require('../db/database');
const { authenticate, requireRole } = require('../middleware/auth');
const { mapUserRow } = require('../utils/nutrition');

const router = express.Router();

router.use(authenticate, requireRole('admin'));

/**
 * @swagger
 * tags:
 *   - name: Admin Portal
 *     description: Clinician verification queue, directory, and platform user management
 */

/**
 * @swagger
 * /api/admin/overview:
 *   get:
 *     summary: Get platform-wide counts for the admin dashboard
 *     tags: [Admin Portal]
 *     security:
 *       - bearerAuth: []
 *     responses:
 *       200:
 *         description: Admin dashboard metrics
 */
router.get('/overview', (_req, res) => {
  const db = getDb();
  const pendingDoctors = db
    .prepare("SELECT COUNT(*) AS c FROM users WHERE role = 'doctor' AND approval_status = 'pending'")
    .get().c;
  const approvedDoctors = db
    .prepare("SELECT COUNT(*) AS c FROM users WHERE role = 'doctor' AND approval_status = 'approved'")
    .get().c;
  const totalUsers = db.prepare("SELECT COUNT(*) AS c FROM users WHERE role = 'user'").get().c;
  const linkedUsers = db
    .prepare("SELECT COUNT(*) AS c FROM users WHERE role = 'user' AND doctor_code IS NOT NULL AND doctor_code != ''")
    .get().c;
  const openAlerts = db.prepare('SELECT COUNT(*) AS c FROM alerts WHERE resolved = 0').get().c;

  return res.json({
    pendingDoctors,
    approvedDoctors,
    totalUsers,
    linkedUsers,
    soloUsers: totalUsers - linkedUsers,
    openAlerts,
  });
});

/**
 * @swagger
 * /api/admin/doctors:
 *   get:
 *     summary: List clinicians filtered by approval status
 *     tags: [Admin Portal]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: query
 *         name: approvalStatus
 *         schema:
 *           type: string
 *           enum: [pending, approved, rejected, all]
 *           default: pending
 *     responses:
 *       200:
 *         description: List of doctors
 */
router.get('/doctors', (req, res) => {
  const db = getDb();
  const status = String(req.query.approvalStatus || 'pending').toLowerCase();

  const rows =
    status === 'all'
      ? db.prepare("SELECT * FROM users WHERE role = 'doctor' ORDER BY created_at DESC").all()
      : db
          .prepare("SELECT * FROM users WHERE role = 'doctor' AND approval_status = ? ORDER BY created_at DESC")
          .all(status);

  return res.json({ doctors: rows.map(mapUserRow) });
});

/**
 * @swagger
 * /api/admin/doctors/{doctorId}/approve:
 *   patch:
 *     summary: Approve a pending clinician and assign a clinic enrollment code
 *     tags: [Admin Portal]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: path
 *         name: doctorId
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       200:
 *         description: Doctor approved
 *       404:
 *         description: Doctor not found
 */
router.patch('/doctors/:doctorId/approve', (req, res) => {
  const db = getDb();
  const doc = db
    .prepare("SELECT * FROM users WHERE id = ? AND role = 'doctor'")
    .get(req.params.doctorId);

  if (!doc) {
    return res.status(404).json({ error: 'Doctor not found' });
  }

  const generatedCode =
    doc.clinic_code || `DOC-${1000 + Math.floor(Math.random() * 9000)}`;

  db.prepare(`
    UPDATE users
    SET approval_status = 'approved',
        account_status = 'active',
        clinic_code = ?,
        title = COALESCE(NULLIF(title, 'Clinician Applicant'), 'Verified Dietitian'),
        updated_at = datetime('now')
    WHERE id = ?
  `).run(generatedCode, doc.id);

  const updated = mapUserRow(db.prepare('SELECT * FROM users WHERE id = ?').get(doc.id));
  return res.json({ doctor: updated });
});

/**
 * @swagger
 * /api/admin/doctors/{doctorId}/reject:
 *   patch:
 *     summary: Reject a clinician application
 *     tags: [Admin Portal]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: path
 *         name: doctorId
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       200:
 *         description: Doctor rejected
 *       404:
 *         description: Doctor not found
 */
router.patch('/doctors/:doctorId/reject', (req, res) => {
  const db = getDb();
  const result = db
    .prepare(
      "UPDATE users SET approval_status = 'rejected', updated_at = datetime('now') WHERE id = ? AND role = 'doctor'"
    )
    .run(req.params.doctorId);

  if (result.changes === 0) {
    return res.status(404).json({ error: 'Doctor not found' });
  }

  const updated = mapUserRow(db.prepare('SELECT * FROM users WHERE id = ?').get(req.params.doctorId));
  return res.json({ doctor: updated });
});

/**
 * @swagger
 * /api/admin/users:
 *   get:
 *     summary: List platform patient users with doctor-connection filter and search
 *     tags: [Admin Portal]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: query
 *         name: filter
 *         schema:
 *           type: string
 *           enum: [all, linked, solo]
 *           default: all
 *       - in: query
 *         name: q
 *         schema:
 *           type: string
 *     responses:
 *       200:
 *         description: Platform users list
 */
router.get('/users', (req, res) => {
  const db = getDb();
  const filter = String(req.query.filter || 'all').toLowerCase();
  const q = String(req.query.q || '').trim().toLowerCase();

  const clauses = ["role = 'user'"];
  const params = [];

  if (filter === 'linked') {
    clauses.push("doctor_code IS NOT NULL AND doctor_code != ''");
  } else if (filter === 'solo') {
    clauses.push("(doctor_code IS NULL OR doctor_code = '')");
  }

  if (q) {
    clauses.push('(lower(full_name) LIKE ? OR lower(email) LIKE ? OR lower(id) LIKE ?)');
    params.push(`%${q}%`, `%${q}%`, `%${q}%`);
  }

  const rows = db
    .prepare(`SELECT * FROM users WHERE ${clauses.join(' AND ')} ORDER BY created_at DESC`)
    .all(...params);

  return res.json({ users: rows.map(mapUserRow) });
});

/**
 * @swagger
 * /api/admin/users/{userId}/toggle-suspend:
 *   patch:
 *     summary: Toggle active/suspended status for a user or doctor account
 *     tags: [Admin Portal]
 *     security:
 *       - bearerAuth: []
 *     parameters:
 *       - in: path
 *         name: userId
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       200:
 *         description: Account status toggled
 *       404:
 *         description: User not found
 */
router.patch('/users/:userId/toggle-suspend', (req, res) => {
  const db = getDb();
  const row = db.prepare('SELECT * FROM users WHERE id = ?').get(req.params.userId);
  if (!row) {
    return res.status(404).json({ error: 'User not found' });
  }
  if (row.role === 'admin') {
    return res.status(400).json({ error: 'Cannot suspend an admin account' });
  }

  const nextStatus = row.account_status === 'suspended' ? 'active' : 'suspended';
  db.prepare("UPDATE users SET account_status = ?, updated_at = datetime('now') WHERE id = ?").run(
    nextStatus,
    row.id
  );

  const updated = mapUserRow(db.prepare('SELECT * FROM users WHERE id = ?').get(row.id));
  return res.json({ user: updated });
});

module.exports = router;
