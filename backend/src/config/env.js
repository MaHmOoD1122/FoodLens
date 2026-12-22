const path = require('path');
const dotenv = require('dotenv');

dotenv.config({ path: path.resolve(__dirname, '../../.env') });

const backendRoot = path.resolve(__dirname, '../..');

function resolveBackendPath(targetPath, fallbackRelative) {
  const chosen = targetPath || fallbackRelative;
  return path.isAbsolute(chosen) ? chosen : path.resolve(backendRoot, chosen);
}

const env = {
  port: Number(process.env.PORT || 5000),
  nodeEnv: process.env.NODE_ENV || 'development',
  jwtSecret: process.env.JWT_SECRET || 'foodlens-dev-jwt-secret-change-in-production',
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '7d',
  dbPath: resolveBackendPath(process.env.DB_PATH, 'data/foodlens.db'),
  uploadDir: resolveBackendPath(process.env.UPLOAD_DIR, 'uploads'),
  aiServiceUrl: (process.env.AI_SERVICE_URL || 'http://localhost:8001')
    .trim()
    .replace(/\/+$/, ''),
  aiTimeoutMs: Number(process.env.AI_TIMEOUT_MS || 30000),
};

module.exports = env;
