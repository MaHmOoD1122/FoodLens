const jwt = require('jsonwebtoken');
const env = require('../config/env');
const { getDb } = require('../db/database');
const { mapUserRow } = require('../utils/nutrition');

function signToken(user) {
  return jwt.sign(
    {
      sub: user.id,
      email: user.email,
      role: user.role,
    },
    env.jwtSecret,
    { expiresIn: env.jwtExpiresIn }
  );
}

function authenticate(req, res, next) {
  const authHeader = req.headers.authorization || '';
  if (!authHeader.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Missing or invalid Authorization header' });
  }

  const token = authHeader.slice(7).trim();
  let payload;
  try {
    payload = jwt.verify(token, env.jwtSecret);
  } catch {
    return res.status(401).json({ error: 'Invalid or expired token' });
  }

  const db = getDb();
  const row = db.prepare('SELECT * FROM users WHERE id = ?').get(payload.sub);
  if (!row) {
    return res.status(401).json({ error: 'User account not found' });
  }
  if (row.account_status === 'suspended') {
    return res.status(403).json({ error: 'Account is suspended' });
  }

  req.user = mapUserRow(row);
  return next();
}

function requireRole(...roles) {
  return (req, res, next) => {
    if (!req.user) {
      return res.status(401).json({ error: 'Unauthorized' });
    }
    if (!roles.includes(req.user.role)) {
      return res.status(403).json({
        error: `Forbidden: requires role ${roles.join(' or ')}`,
      });
    }
    if (req.user.role === 'doctor' && req.user.approvalStatus !== 'approved') {
      return res.status(403).json({
        error: `Doctor account status is '${req.user.approvalStatus}'. Admin approval is required.`,
      });
    }
    return next();
  };
}

module.exports = {
  signToken,
  authenticate,
  requireRole,
};
