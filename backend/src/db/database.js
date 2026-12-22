const fs = require('node:fs');
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');
const env = require('../config/env');

let dbInstance = null;

function initDatabase(customDbPath) {
  if (dbInstance && !customDbPath) {
    return dbInstance;
  }

  const targetPath = customDbPath || env.dbPath;
  if (targetPath !== ':memory:') {
    fs.mkdirSync(path.dirname(targetPath), { recursive: true });
  }

  const db = new DatabaseSync(targetPath);
  db.exec('PRAGMA foreign_keys = ON;');
  db.exec('PRAGMA journal_mode = WAL;');

  db.exec(`
    CREATE TABLE IF NOT EXISTS users (
      id TEXT PRIMARY KEY,
      full_name TEXT NOT NULL,
      email TEXT NOT NULL UNIQUE,
      password_hash TEXT NOT NULL,
      role TEXT NOT NULL CHECK(role IN ('user', 'doctor', 'admin')),
      approval_status TEXT NOT NULL DEFAULT 'approved' CHECK(approval_status IN ('pending', 'approved', 'rejected')),
      account_status TEXT NOT NULL DEFAULT 'active' CHECK(account_status IN ('active', 'suspended')),
      clinic_code TEXT UNIQUE,
      org TEXT,
      specialty TEXT,
      license_number TEXT,
      title TEXT,
      allergies_json TEXT NOT NULL DEFAULT '[]',
      no_allergies INTEGER NOT NULL DEFAULT 1,
      goal_title TEXT NOT NULL DEFAULT 'Maintain weight',
      activity_label TEXT NOT NULL DEFAULT 'Moderate',
      calorie_adjust INTEGER NOT NULL DEFAULT 0,
      sex TEXT NOT NULL DEFAULT 'male',
      height_cm REAL NOT NULL DEFAULT 175.0,
      weight_kg REAL NOT NULL DEFAULT 70.0,
      age INTEGER NOT NULL DEFAULT 25,
      target_calories INTEGER NOT NULL DEFAULT 2000,
      protein_target_g INTEGER NOT NULL DEFAULT 150,
      carbs_target_g INTEGER NOT NULL DEFAULT 225,
      fats_target_g INTEGER NOT NULL DEFAULT 56,
      clinical_note TEXT NOT NULL DEFAULT '',
      allergy_gate INTEGER NOT NULL DEFAULT 0,
      doctor_code TEXT,
      doctor_name TEXT,
      created_at TEXT NOT NULL DEFAULT (datetime('now')),
      updated_at TEXT NOT NULL DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS foods (
      id TEXT PRIMARY KEY,
      label TEXT UNIQUE,
      name TEXT NOT NULL,
      portion TEXT NOT NULL,
      portion_grams INTEGER NOT NULL DEFAULT 250,
      kcal INTEGER NOT NULL,
      protein_g INTEGER NOT NULL DEFAULT 0,
      carbs_g INTEGER NOT NULL DEFAULT 0,
      fats_g INTEGER NOT NULL DEFAULT 0,
      ingredients_json TEXT NOT NULL DEFAULT '[]',
      typical_allergens_json TEXT NOT NULL DEFAULT '[]',
      is_estimate INTEGER NOT NULL DEFAULT 0,
      meal_type TEXT NOT NULL DEFAULT 'General Meal'
    );

    CREATE TABLE IF NOT EXISTS scan_history (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      image_path TEXT,
      is_mock INTEGER NOT NULL DEFAULT 0,
      model_version TEXT,
      dish_name TEXT NOT NULL,
      meal_name TEXT NOT NULL,
      meal_type TEXT NOT NULL,
      match_percent REAL NOT NULL,
      accuracy INTEGER NOT NULL,
      portion_grams INTEGER NOT NULL,
      calories INTEGER NOT NULL,
      protein_g INTEGER NOT NULL,
      carbs_g INTEGER NOT NULL,
      fats_g INTEGER NOT NULL,
      ingredients_json TEXT NOT NULL DEFAULT '[]',
      detected_allergens_json TEXT NOT NULL DEFAULT '[]',
      matched_allergens_json TEXT NOT NULL DEFAULT '[]',
      critical_ingredients_json TEXT NOT NULL DEFAULT '[]',
      has_allergy_conflict INTEGER NOT NULL DEFAULT 0,
      low_confidence INTEGER NOT NULL DEFAULT 0,
      predictions_json TEXT NOT NULL DEFAULT '[]',
      insight TEXT NOT NULL DEFAULT '',
      raw_ai_response_json TEXT,
      created_at TEXT NOT NULL DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS meals (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      title TEXT NOT NULL,
      meal_type TEXT NOT NULL DEFAULT 'Meal',
      time_label TEXT NOT NULL,
      logged_date TEXT NOT NULL,
      grams INTEGER NOT NULL DEFAULT 250,
      kcal INTEGER NOT NULL,
      protein_g INTEGER NOT NULL DEFAULT 0,
      carbs_g INTEGER NOT NULL DEFAULT 0,
      fats_g INTEGER NOT NULL DEFAULT 0,
      has_allergy_warning INTEGER NOT NULL DEFAULT 0,
      matched_allergens_json TEXT NOT NULL DEFAULT '[]',
      image_path TEXT,
      scan_id TEXT,
      created_at TEXT NOT NULL DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS protocols (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      doctor_id TEXT REFERENCES users(id) ON DELETE SET NULL,
      name TEXT NOT NULL,
      kcal INTEGER NOT NULL,
      carb_pct INTEGER NOT NULL,
      prot_pct INTEGER NOT NULL,
      fat_pct INTEGER NOT NULL,
      cat TEXT NOT NULL,
      badge TEXT NOT NULL DEFAULT 'Clinical',
      description TEXT NOT NULL,
      allergens_json TEXT NOT NULL DEFAULT '[]',
      assigned_count INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS protocol_assignments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      protocol_id INTEGER NOT NULL REFERENCES protocols(id) ON DELETE CASCADE,
      patient_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      doctor_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      assigned_at TEXT NOT NULL DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS alerts (
      id TEXT PRIMARY KEY,
      patient_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      doctor_code TEXT,
      type TEXT NOT NULL CHECK(type IN ('allergy', 'calorie')),
      title TEXT NOT NULL,
      time_label TEXT NOT NULL,
      item TEXT,
      detail TEXT NOT NULL,
      resolved INTEGER NOT NULL DEFAULT 0,
      resolved_at TEXT,
      created_at TEXT NOT NULL DEFAULT (datetime('now'))
    );
  `);

  // Lightweight column migrations for existing local SQLite databases
  const ensureColumns = (table, specs) => {
    const cols = new Set(db.prepare(`PRAGMA table_info(${table})`).all().map((c) => c.name));
    for (const [col, def] of specs) {
      if (!cols.has(col)) {
        db.exec(`ALTER TABLE ${table} ADD COLUMN ${col} ${def};`);
      }
    }
  };

  ensureColumns('foods', [
    ['label', 'TEXT'],
    ['typical_allergens_json', "TEXT NOT NULL DEFAULT '[]'"],
    ['is_estimate', 'INTEGER NOT NULL DEFAULT 0'],
  ]);
  db.exec('CREATE UNIQUE INDEX IF NOT EXISTS idx_foods_label ON foods(label);');

  ensureColumns('scan_history', [
    ['low_confidence', 'INTEGER NOT NULL DEFAULT 0'],
    ['predictions_json', "TEXT NOT NULL DEFAULT '[]'"],
  ]);

  if (customDbPath && dbInstance) {
    dbInstance.close();
    dbInstance = null;
  }

  dbInstance = db;
  return db;
}

function getDb() {
  if (!dbInstance) {
    return initDatabase();
  }
  return dbInstance;
}

function closeDatabase() {
  if (dbInstance) {
    dbInstance.close();
    dbInstance = null;
  }
}

module.exports = {
  initDatabase,
  getDb,
  closeDatabase,
};
