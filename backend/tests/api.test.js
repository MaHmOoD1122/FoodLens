const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');

const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'foodlens-test-'));
process.env.NODE_ENV = 'test';
process.env.PORT = '0';
process.env.DB_PATH = path.join(tmpDir, 'test.db');
process.env.UPLOAD_DIR = path.join(tmpDir, 'uploads');
process.env.AI_SERVICE_URL = 'http://localhost:8001';
process.env.AI_TIMEOUT_MS = '30000';

const env = require('../src/config/env');
const { initDatabase, closeDatabase, getDb } = require('../src/db/database');
const { seedDatabase } = require('../src/db/seed');
const { createApp } = require('../src/app');
const { DISH_NUTRITION_CATALOG } = require('../src/data/dishNutritionCatalog');

let server;
let baseUrl;

async function request(route, { method = 'GET', token, body, formData } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;

  let payload;
  if (formData) {
    payload = formData;
  } else if (body !== undefined) {
    headers['Content-Type'] = 'application/json';
    payload = JSON.stringify(body);
  }

  const res = await fetch(`${baseUrl}${route}`, {
    method,
    headers,
    body: payload,
  });
  const text = await res.text();
  let json = null;
  try {
    json = JSON.parse(text);
  } catch {
    json = text;
  }
  return { status: res.status, data: json, headers: res.headers };
}

describe('FoodLens Backend & FastAPI AI Integration', () => {
  before(async () => {
    const db = initDatabase(env.dbPath);
    seedDatabase(db);
    const app = createApp();
    await new Promise((resolve) => {
      server = app.listen(0, '127.0.0.1', () => {
        const addr = server.address();
        baseUrl = `http://127.0.0.1:${addr.port}`;
        resolve();
      });
    });
  });

  after(async () => {
    if (server) {
      await new Promise((resolve) => server.close(resolve));
    }
    closeDatabase();
    try {
      fs.rmSync(tmpDir, { recursive: true, force: true, maxRetries: 5, retryDelay: 50 });
    } catch {
      // Ignore Windows temp file lock cleanup
    }
  });

  it('serves /health and Swagger OpenAPI spec (/api-docs.json & /api-docs)', async () => {
    const health = await request('/health');
    assert.equal(health.status, 200);
    assert.equal(health.data.status, 'ok');
    assert.equal(health.data.aiServiceUrl, 'http://localhost:8001');
    assert.equal(health.data.aiTimeoutMs, 30000);

    const spec = await request('/api-docs.json');
    assert.equal(spec.status, 200);
    assert.ok(spec.data.paths['/api/ai/analyze-meal']);
    assert.ok(spec.data.paths['/api/auth/login']);

    const ui = await fetch(`${baseUrl}/api-docs/`);
    assert.equal(ui.status, 200);
    const html = await ui.text();
    assert.match(html, /Swagger UI/i);
  });

  it('covers all 101 Food_Lens_Model class_names.json labels in nutrition catalog & DB', () => {
    const classNamesPath = path.resolve(__dirname, '../../Food_Lens_Model/class_names.json');
    const classNames = JSON.parse(fs.readFileSync(classNamesPath, 'utf8'));
    assert.equal(classNames.length, 101);

    const db = getDb();
    for (const label of classNames) {
      assert.ok(DISH_NUTRITION_CATALOG[label], `Missing label in catalog: ${label}`);
      const row = db.prepare('SELECT * FROM foods WHERE label = ?').get(label);
      assert.ok(row, `Missing label in foods DB table: ${label}`);
      if (label !== 'caesar_salad') {
        assert.equal(row.is_estimate, 1, `Expected added dish ${label} to be marked is_estimate = 1`);
      }
    }
  });

  it('registers a new patient, checks email, updates profile, looks up clinic, and logs meals', async () => {
    const taken = await request('/api/auth/check-email?email=alex@example.com');
    assert.equal(taken.status, 200);
    assert.equal(taken.data.taken, true);

    const clinic = await request('/api/users/clinics/lookup?code=DOC-8849');
    assert.equal(clinic.status, 200);
    assert.equal(clinic.data.doctor.code, 'DOC-8849');

    const reg = await request('/api/auth/register', {
      method: 'POST',
      body: {
        fullName: 'Sara Test',
        email: 'sara.test@example.com',
        password: 'Password123!',
        allergies: ['Peanuts', 'Dairy'],
        goalTitle: 'Lose weight',
        activityLabel: 'Moderate',
        sex: 'female',
        heightCm: 165,
        weightKg: 62,
        age: 25,
        doctorCode: 'DOC-8849',
      },
    });
    assert.equal(reg.status, 201);
    assert.ok(reg.data.token);
    assert.equal(reg.data.user.doctorCode, 'DOC-8849');
    assert.deepEqual(reg.data.user.allergies, ['Peanuts', 'Dairy']);

    const update = await request('/api/users/profile', {
      method: 'PUT',
      token: reg.data.token,
      body: { weightKg: 60, allergies: ['Peanuts'] },
    });
    assert.equal(update.status, 200);
    assert.equal(update.data.user.weightKg, 60);
    assert.deepEqual(update.data.user.allergies, ['Peanuts']);

    const foods = await request('/api/meals/foods?q=pad_thai');
    assert.equal(foods.status, 200);
    assert.equal(foods.data.foods[0].label, 'pad_thai');
    assert.equal(foods.data.foods[0].isEstimate, true);

    const logged = await request('/api/meals', {
      method: 'POST',
      token: reg.data.token,
      body: {
        title: 'Grilled Salmon',
        mealType: 'Lunch',
        grams: 220,
        kcal: 410,
        proteinG: 42,
        carbsG: 2,
        fatsG: 25,
      },
    });
    assert.equal(logged.status, 201);

    const meals = await request('/api/meals', { token: reg.data.token });
    assert.equal(meals.status, 200);
    assert.equal(meals.data.meals.length, 1);

    const stats = await request('/api/meals/stats?range=week', { token: reg.data.token });
    assert.equal(stats.status, 200);
    assert.ok(stats.data.dailyAverage > 0);
  });

  it('calls POST {AI_SERVICE_URL}/predict with field "file", returns all 3 predictions, and uses "may contain" wording', async () => {
    let receivedFileField = false;
    let receivedPath = '';
    const fastApiStub = http.createServer((req, res) => {
      receivedPath = req.url;
      if (req.method === 'GET' && req.url === '/health') {
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({ status: 'ok', classes: 101 }));
        return;
      }

      const chunks = [];
      req.on('data', (c) => chunks.push(c));
      req.on('end', () => {
        const raw = Buffer.concat(chunks).toString('utf8');
        if (raw.includes('name="file"')) receivedFileField = true;
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(
          JSON.stringify({
            predictions: [
              { label: 'pad_thai', name: 'Pad Thai', confidence: 0.42 },
              { label: 'ramen', name: 'Ramen', confidence: 0.31 },
              { label: 'french_fries', name: 'French Fries', confidence: 0.12 },
            ],
            low_confidence: true,
          })
        );
      });
    });

    await new Promise((resolve) => fastApiStub.listen(0, '127.0.0.1', resolve));
    const stubPort = fastApiStub.address().port;

    const prevUrl = env.aiServiceUrl;
    env.aiServiceUrl = `http://127.0.0.1:${stubPort}`;

    try {
      const statusRes = await request('/api/ai/status');
      assert.equal(statusRes.status, 200);
      assert.equal(statusRes.data.reachable, true);
      assert.equal(statusRes.data.aiHealth.classes, 101);

      const login = await request('/api/auth/login', {
        method: 'POST',
        body: { email: 'alex@example.com', password: 'NutriLover2024!' },
      });
      const form = new FormData();
      form.append(
        'file',
        new Blob([Buffer.from('fake-jpeg-bytes')], { type: 'image/jpeg' }),
        'plate.jpg'
      );

      const scan = await request('/api/ai/analyze-meal', {
        method: 'POST',
        token: login.data.token,
        formData: form,
      });

      assert.equal(scan.status, 200);
      assert.equal(receivedPath, '/predict');
      assert.equal(receivedFileField, true);
      assert.equal(scan.data.lowConfidence, true);
      assert.equal(scan.data.confirmRequired, true);
      assert.equal(scan.data.predictions.length, 3);
      assert.equal(scan.data.predictions[0].label, 'pad_thai');
      assert.equal(scan.data.predictions[0].isNutritionEstimate, true);
      assert.equal(scan.data.predictions[1].label, 'ramen');
      assert.equal(scan.data.predictions[2].label, 'french_fries');
      assert.equal(scan.data.hasAllergyConflict, true);
      assert.ok(scan.data.matchedAllergens.includes('Peanuts'));

      const serialized = JSON.stringify(scan.data);
      assert.match(serialized, /may contain/i);
      assert.doesNotMatch(serialized, /\bsafe\b|\ballergen[- ]free\b/i);

      // Even evaluate-food must never say safe or allergen-free
      const evalFood = await request('/api/ai/evaluate-food', {
        method: 'POST',
        token: login.data.token,
        body: { label: 'french_fries', name: 'French Fries', calories: 430 },
      });
      assert.equal(evalFood.status, 200);
      const evalSerialized = JSON.stringify(evalFood.data);
      assert.match(evalSerialized, /may contain/i);
      assert.doesNotMatch(evalSerialized, /\bsafe\b|\ballergen[- ]free\b/i);
    } finally {
      env.aiServiceUrl = prevUrl;
      await new Promise((resolve) => fastApiStub.close(resolve));
    }
  });

  it('returns 503 with a clear message and never falls back to mock when AI service is down', async () => {
    // Bind an ephemeral server and immediately close it to get an unused port
    const temp = http.createServer();
    await new Promise((resolve) => temp.listen(0, '127.0.0.1', resolve));
    const closedPort = temp.address().port;
    await new Promise((resolve) => temp.close(resolve));

    const prevUrl = env.aiServiceUrl;
    env.aiServiceUrl = `http://127.0.0.1:${closedPort}`;

    try {
      const login = await request('/api/auth/login', {
        method: 'POST',
        body: { email: 'alex@example.com', password: 'NutriLover2024!' },
      });
      const form = new FormData();
      form.append(
        'file',
        new Blob([Buffer.from('fake-jpeg-bytes')], { type: 'image/jpeg' }),
        'plate.jpg'
      );

      const scan = await request('/api/ai/analyze-meal', {
        method: 'POST',
        token: login.data.token,
        formData: form,
      });

      assert.equal(scan.status, 503);
      assert.match(scan.data.error, /unavailable/i);
    } finally {
      env.aiServiceUrl = prevUrl;
    }
  });

  it('supports Doctor portal and Admin approval workflows with RBAC', async () => {
    const docLogin = await request('/api/auth/login', {
      method: 'POST',
      body: { email: 'doctor@foodlens.com', password: 'Doctor123!' },
    });
    assert.equal(docLogin.status, 200);
    const docToken = docLogin.data.token;

    const patients = await request('/api/doctor/patients', { token: docToken });
    assert.equal(patients.status, 200);
    assert.ok(patients.data.patients.length >= 1);

    const targets = await request('/api/doctor/patients/user-001/targets', {
      method: 'PUT',
      token: docToken,
      body: {
        ceiling: 1900,
        protein: 150,
        carbs: 190,
        fat: 60,
        note: 'Updated by test clinician',
        gate: true,
      },
    });
    assert.equal(targets.status, 200);
    assert.equal(targets.data.patient.ceiling, 1900);

    const alerts = await request('/api/doctor/alerts?status=open', { token: docToken });
    assert.equal(alerts.status, 200);
    assert.ok(alerts.data.alerts.length >= 1);

    const newProto = await request('/api/doctor/protocols', {
      method: 'POST',
      token: docToken,
      body: {
        name: 'Test Cut Plan',
        kcal: 1750,
        carb: 35,
        prot: 40,
        fat: 25,
        cat: 'Weight Loss',
      },
    });
    assert.equal(newProto.status, 201);

    const assign = await request(`/api/doctor/protocols/${newProto.data.protocol.id}/assign`, {
      method: 'POST',
      token: docToken,
      body: { patientId: 'user-001' },
    });
    assert.equal(assign.status, 200);

    const docReg = await request('/api/auth/register-doctor', {
      method: 'POST',
      body: {
        fullName: 'Dr. Test Applicant',
        email: 'newdoc@clinic.com',
        password: 'Doctor123!',
        specialty: 'Metabolism',
        org: 'Test Clinic',
        licenseNumber: 'LIC-TEST-1',
      },
    });
    assert.equal(docReg.status, 201);
    assert.equal(docReg.data.user.approvalStatus, 'pending');

    const blocked = await request('/api/doctor/patients', { token: docReg.data.token });
    assert.equal(blocked.status, 403);

    const adminLogin = await request('/api/auth/login', {
      method: 'POST',
      body: { email: 'admin@foodlens.com', password: 'Admin123!' },
    });
    assert.equal(adminLogin.status, 200);
    const adminToken = adminLogin.data.token;

    const approved = await request(`/api/admin/doctors/${docReg.data.user.id}/approve`, {
      method: 'PATCH',
      token: adminToken,
    });
    assert.equal(approved.status, 200);
    assert.equal(approved.data.doctor.approvalStatus, 'approved');
    assert.ok(approved.data.doctor.clinicCode.startsWith('DOC-'));

    const overview = await request('/api/admin/overview', { token: adminToken });
    assert.equal(overview.status, 200);
    assert.ok(overview.data.approvedDoctors >= 2);
  });
});
