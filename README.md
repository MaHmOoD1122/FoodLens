# FoodLens

FoodLens is a cross-platform nutrition tracking, AI meal scanning, and allergen-awareness mobile application built with **Flutter**, backed by **Supabase (PostgreSQL)** and connected to the deployed **FoodLens AI** FastAPI recognition service. It supports **Clients / Patients**, **Verified Doctors / Clinicians**, and **Administrators** with role-based access control and Row Level Security (RLS).

## Download Android APK

[![Download FoodLens APK](https://img.shields.io/badge/Download-FoodLens%20APK-15803D?style=for-the-badge&logo=android&logoColor=white)](https://github.com/MaHmOoD1122/FoodLens/releases/latest/download/FoodLens.apk)

- Direct clickable download: **[Download FoodLens.apk (Latest Release)](https://github.com/MaHmOoD1122/FoodLens/releases/latest/download/FoodLens.apk)**
- Releases page: **[https://github.com/MaHmOoD1122/FoodLens/releases/latest](https://github.com/MaHmOoD1122/FoodLens/releases/latest)**

> **Note:** Make sure `FoodLens.apk` is attached to your latest GitHub Release on `MaHmOoD1122/FoodLens` (the `INTERNET` permission is already configured in `android/app/src/main/AndroidManifest.xml`).

---

## Overview

FoodLens brings nutrition tracking, allergy safety, and clinician oversight into one app with strict role separation:
- **Client / Patient:** Scan food photos via the live AI model (with 3 ranked predictions and explicit user confirmation), search the database, log meals with calories and macros (protein, carbs, fats), view consistent Week/Month/Year statistics, manage body profile, goals, and allergies, receive in-app notifications, and connect to a verified doctor.
- **Verified Doctor / Clinician:** Complete multi-step verification (specialty, clinic affiliation, license number, document upload) before entering pending admin review. Once approved, manage consenting patients, alerts, dietary protocols, and macro/calorie targets.
- **Administrator:** Review and approve or reject clinician applications, browse the clinician directory, link/unlink patients and doctors, and manage platform user access.

---

## Key Features

- **Live AI Meal Recognition:** Connects directly to the deployed FoodLens FastAPI service (`POST /predict`, 101 Food-101 classes) via `FoodLensAiService` with a 60 s timeout and automatic retry on cold-start timeouts, `502`, or `503`.
- **Confirmation-First Logging:** Displays all 3 ranked predictions, confidence scores, low-confidence warnings, exact DB label lookup, estimated nutrition, and **`May contain`** allergen wording. Never auto-saves a prediction.
- **Honest Missing-Data Handling:** When a food label is missing or unverified in the database, the app clearly displays **`Not available`** instead of `0 kcal`, `0 grams`, or `0%`.
- **Food-101 Seed Catalog:** Includes `supabase/seed/foods_101.json` (101 unique labels), a Python generator script, and an idempotent SQL migration (`supabase/migrations/20261224000002_seed_foods_101.sql`).
- **Supabase Auth, RLS & Repositories:** Structured repository layer for profiles, allergies, foods, meal diary, doctor workflows, and admin RPCs.
- **Consistent Nutrition Analytics:** Home, Diary, and Statistics (Week, Month, Year) share one source of truth with active-day averaging and per-meal macro breakdowns.

---

## Project Structure

```text
lib/
├── main.dart
├── common.dart
├── foodlens_api.dart
├── models.dart
├── state.dart
├── theme.dart
├── widgets.dart
├── config/
│   ├── ai_config.dart
│   └── supabase_config.dart
├── repositories/
│   ├── admin_repository.dart
│   ├── allergy_repository.dart
│   ├── doctor_repository.dart
│   ├── food_repository.dart
│   ├── meal_diary_repository.dart
│   └── profile_repository.dart
├── services/
│   ├── ai_scan_service.dart
│   ├── allergen_scan_service.dart
│   ├── foodlens_ai_service.dart
│   └── local_auth_service.dart
└── screens/
    ├── auth/
    │   ├── login.dart
    │   └── sign_up.dart
    ├── user_screens/
    │   ├── allergies_page.dart
    │   ├── allergy_alert_screen.dart
    │   ├── analysis_screen.dart
    │   ├── body_profile_page.dart
    │   ├── connect_doctor_page.dart
    │   ├── diary_page.dart
    │   ├── done_page.dart
    │   ├── food_search.dart
    │   ├── goal_page.dart
    │   ├── home_page.dart
    │   ├── main_tabs.dart
    │   ├── notifications_sheet.dart
    │   ├── profile_page.dart
    │   ├── role_placeholders.dart
    │   ├── scanner.dart
    │   └── stats_page.dart
    ├── doctor_screens/
    │   ├── alerts_page.dart
    │   ├── doctor_profile_page.dart
    │   ├── doctor_shell.dart
    │   ├── patients_page.dart
    │   ├── protocols_page.dart
    │   ├── register_page.dart
    │   └── targets_sheet.dart
    └── admin_screens/
        ├── admin_profile_screen.dart
        ├── admin_shell.dart
        ├── clinician_approvals_screen.dart
        ├── clinician_directory_screen.dart
        └── platform_users_screen.dart

supabase/
├── migrations/
│   ├── 20261222000001_profile_target_columns.sql
│   ├── 20261222000002_rpc_and_security_helpers.sql
│   ├── 20261222000003_seed_allergens_idempotent.sql
│   ├── 20261223000001_admin_management_rpcs.sql
│   ├── 20261224000001_meal_diary_rls_and_constraints.sql
│   ├── 20261224000002_seed_foods_101.sql
│   └── README.md
└── seed/
    ├── foods_101.json
    └── generate_foods_101_sql.py
```

---

## Configuration (`.env`)

Copy `.env.example` to `.env` in the project root (no quotes, no spaces, no trailing slash, and **no secrets**):

```env
AI_SERVICE_URL=https://foodlens-production-aa1441af.up.railway.app
AI_TIMEOUT_MS=60000
```

VS Code launch configurations are included in `.vscode/launch.json` with `--dart-define-from-file=.env` preconfigured. `AiConfig` also includes a safe default URL so the app works even if launched without the flag.

---

## Getting Started

1. **Clone the repository:**
   ```bash
   git clone https://github.com/MaHmOoD1122/FoodLens.git
   cd FoodLens
   ```
2. **Install dependencies:**
   ```bash
   flutter pub get
   ```
3. **Create `.env` from the example:**
   ```bash
   cp .env.example .env
   ```
4. **Apply Supabase migrations (Supabase Dashboard → SQL Editor):**
   Run the SQL files in `supabase/migrations/` in filename order, including:
   - `20261224000001_meal_diary_rls_and_constraints.sql`
   - `20261224000002_seed_foods_101.sql` *(seeds all 101 Food-101 AI labels idempotently)*
5. **Run the application:**
   ```bash
   flutter run -d windows --dart-define-from-file=.env
   ```
6. **Build the release Android APK:**
   ```bash
   flutter build apk --release --dart-define-from-file=.env
   ```
7. **Run analyzer and tests:**
   ```bash
   flutter analyze --no-pub
   flutter test --no-pub
   ```
