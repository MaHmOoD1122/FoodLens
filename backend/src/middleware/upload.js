const fs = require('node:fs');
const path = require('node:path');
const multer = require('multer');
const env = require('../config/env');

fs.mkdirSync(env.uploadDir, { recursive: true });

const storage = multer.diskStorage({
  destination: (_req, _file, cb) => {
    cb(null, env.uploadDir);
  },
  filename: (_req, file, cb) => {
    const ext = path.extname(file.originalname || '') || '.jpg';
    const safeExt = ext.replace(/[^a-zA-Z0-9.]/g, '');
    cb(null, `scan-${Date.now()}-${Math.round(Math.random() * 1e6)}${safeExt}`);
  },
});

const allowedMimeTypes = new Set([
  'image/jpeg',
  'image/jpg',
  'image/png',
  'image/webp',
  'image/heic',
]);

const uploadMealImage = multer({
  storage,
  limits: {
    fileSize: 10 * 1024 * 1024, // 10 MB
  },
  fileFilter: (_req, file, cb) => {
    if (!file.mimetype || allowedMimeTypes.has(file.mimetype.toLowerCase())) {
      cb(null, true);
      return;
    }
    cb(new Error(`Unsupported image type: ${file.mimetype}`));
  },
});

module.exports = { uploadMealImage };
