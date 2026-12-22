const ACTIVITY_FACTORS = {
  Light: 1.375,
  Moderate: 1.55,
  'Very active': 1.725,
};

const GOAL_DELTAS = {
  'Lose weight': -500,
  'Maintain weight': 0,
  'Build muscle': 300,
};

function computeTargetCalories({
  sex = 'male',
  weightKg = 70,
  heightCm = 175,
  age = 25,
  activityLabel = 'Moderate',
  goalTitle = 'Maintain weight',
  calorieAdjust = 0,
}) {
  const s = sex === 'male' ? 5 : sex === 'female' ? -161 : -78;
  const bmr = 10 * Number(weightKg) + 6.25 * Number(heightCm) - 5 * Number(age) + s;
  const factor = ACTIVITY_FACTORS[activityLabel] ?? 1.55;
  const delta = GOAL_DELTAS[goalTitle] ?? 0;
  return Math.max(1000, Math.round(bmr * factor + delta + Number(calorieAdjust || 0)));
}

function defaultMacroTargets(targetCalories) {
  return {
    proteinTargetG: Math.round((targetCalories * 0.30) / 4),
    carbsTargetG: Math.round((targetCalories * 0.45) / 4),
    fatsTargetG: Math.round((targetCalories * 0.25) / 9),
  };
}

function safeJsonParse(raw, fallback) {
  try {
    return raw ? JSON.parse(raw) : fallback;
  } catch {
    return fallback;
  }
}

function formatTimeLabel(grams = 250, date = new Date()) {
  const hours24 = date.getHours();
  const period = hours24 >= 12 ? 'PM' : 'AM';
  const hour12 = hours24 % 12 === 0 ? 12 : hours24 % 12;
  const mins = String(date.getMinutes()).padStart(2, '0');
  return `${hour12}:${mins} ${period} · ${grams}g`;
}

function todayDateString() {
  // Local date, so meals logged just after midnight count for the right day.
  const d = new Date();
  const pad = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

function mapUserRow(row) {
  if (!row) return null;
  return {
    id: row.id,
    fullName: row.full_name,
    email: row.email,
    role: row.role,
    approvalStatus: row.approval_status,
    accountStatus: row.account_status,
    clinicCode: row.clinic_code || null,
    org: row.org || null,
    specialty: row.specialty || null,
    licenseNumber: row.license_number || null,
    title: row.title || null,
    allergies: safeJsonParse(row.allergies_json, []),
    noAllergies: Boolean(row.no_allergies),
    goalTitle: row.goal_title,
    activityLabel: row.activity_label,
    calorieAdjust: row.calorie_adjust,
    sex: row.sex,
    heightCm: row.height_cm,
    weightKg: row.weight_kg,
    age: row.age,
    targetCalories: row.target_calories,
    proteinTargetG: row.protein_target_g,
    carbsTargetG: row.carbs_target_g,
    fatsTargetG: row.fats_target_g,
    clinicalNote: row.clinical_note || '',
    allergyGate: Boolean(row.allergy_gate),
    doctorCode: row.doctor_code || null,
    doctorName: row.doctor_name || null,
    createdAt: row.created_at,
  };
}

function mapMealRow(row) {
  return {
    id: row.id,
    userId: row.user_id,
    title: row.title,
    mealType: row.meal_type,
    timeLabel: row.time_label,
    loggedDate: row.logged_date,
    grams: row.grams,
    kcal: row.kcal,
    proteinG: row.protein_g,
    carbsG: row.carbs_g,
    fatsG: row.fats_g,
    hasAllergyWarning: Boolean(row.has_allergy_warning),
    matchedAllergens: safeJsonParse(row.matched_allergens_json, []),
    imagePath: row.image_path || null,
    scanId: row.scan_id || null,
    createdAt: row.created_at,
  };
}

function mapProtocolRow(row) {
  return {
    id: row.id,
    doctorId: row.doctor_id,
    name: row.name,
    kcal: row.kcal,
    carb: row.carb_pct,
    prot: row.prot_pct,
    fat: row.fat_pct,
    cat: row.cat,
    badge: row.badge,
    desc: row.description,
    allergens: safeJsonParse(row.allergens_json, []),
    assigned: row.assigned_count,
    createdAt: row.created_at,
  };
}

function mapAlertRow(row) {
  return {
    id: row.id,
    pid: row.patient_id,
    patientName: row.patient_name || undefined,
    doctorCode: row.doctor_code || null,
    type: row.type,
    title: row.title,
    time: row.time_label,
    item: row.item || null,
    detail: row.detail,
    resolved: Boolean(row.resolved),
    resolvedAt: row.resolved_at || null,
    createdAt: row.created_at,
  };
}

module.exports = {
  computeTargetCalories,
  defaultMacroTargets,
  safeJsonParse,
  formatTimeLabel,
  todayDateString,
  mapUserRow,
  mapMealRow,
  mapProtocolRow,
  mapAlertRow,
};
