# FoodLens

FoodLens is a cross-platform nutrition tracking, meal scanning, and allergen-awareness mobile application built with **Flutter**, designed to support **Clients / Patients**, **Verified Doctors / Clinicians**, and **Administrators** with role-based access and controlled data sharing[cite: 2].

> **Note:** This repository currently reflects the academic mobile application implementation and documented architecture. Certain AI/computer vision, clinical workflow, and backend authorization features described in the project report represent target capabilities and planned integrations beyond the initial mock/local state.

---

## Overview

Many individuals struggle to monitor daily nutritional intake around fitness goals (weight loss, maintenance, or muscle gain) while checking meals against personal food allergies[cite: 2]. At the same time, clinicians supporting multiple clients need structured visibility into shared records and recommendations without unauthorized access to unrelated patient data[cite: 2].

FoodLens brings these workflows into a single application with role separation across three user types[cite: 2]:
- **Client / Patient:** Scan or log meals, view estimated calories and macros, manage body profile/goals/allergies, connect with a verified doctor, and track progress[cite: 2].
- **Verified Doctor / Clinician:** Manage consenting linked patients, monitor clinical alerts and adherence, create/assign dietary protocols, and view clinic enrollment details[cite: 2].
- **Administrator:** Review and approve/reject doctor registrations, browse the clinician directory, and oversee platform users and connection status[cite: 2].

---

## Key Features

- **Meal Scanning & Nutrition Breakdown:** Capture or select a meal photo, inspect estimated calories, portion size, and macronutrients, search foods, and log meals into the daily diary[cite: 2].
- **Personalized Allergy Warnings:** Configure declared food allergies and intolerances to surface warnings when ingredients match or when ingredient/allergen details are incomplete or uncertain[cite: 2].
- **Onboarding & Goal Calibration:** Guided setup for goals, activity level and daily calorie target, body profile metrics, allergies, and optional doctor connection[cite: 2].
- **Doctor Dashboard & Workflows:** Patients directory with adherence/alert filtering, clinical alerts triage, dietary protocols management, and clinician profile/enrollment code (`DOC-8849` in sample/mock data)[cite: 2].
- **Admin Oversight:** Pending clinician approvals queue, approved clinicians directory, platform users view, and admin session controls[cite: 2].

---

## Project Structure

```text
lib/
├── main.dart
├── common.dart
├── models.dart
├── state.dart
├── theme.dart
├── widgets.dart
├── services/
│   ├── allergen_scan_service.dart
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
