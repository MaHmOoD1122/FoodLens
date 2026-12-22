# FoodLens

FoodLens is a cross-platform nutrition tracking, meal scanning, and allergen-awareness mobile application built with **Flutter**, designed to support **Clients / Patients**, **Verified Doctors / Clinicians**, and **Administrators** with role-based access and controlled data sharing.

> **Note:** This repository reflects the mobile application implementation and documented architecture. Certain AI/computer vision, clinical workflow, and backend authorization features described in the project documentation represent target capabilities and planned integrations beyond the initial mock/local state.

---

## Overview

Many individuals struggle to monitor daily nutritional intake around fitness goals (weight loss, maintenance, or muscle gain) while checking meals against personal food allergies. At the same time, clinicians supporting multiple clients need structured visibility into shared records and recommendations without unauthorized access to unrelated patient data.

FoodLens brings these workflows into a single application with role separation across three user types:
- **Client / Patient:** Scan or log meals, view estimated calories and macros, manage body profile, goals, and allergies, connect with a verified doctor, and track daily/weekly progress.
- **Verified Doctor / Clinician:** Manage consenting linked patients, monitor clinical alerts and adherence, create and assign dietary protocols, and view clinic enrollment details.
- **Administrator:** Review and approve or reject doctor registrations, browse the clinician directory, and oversee platform users and connection status.

---

## Key Features

- **Meal Scanning & Nutrition Breakdown:** Capture or select a meal photo, inspect estimated calories, portion size, and macronutrients, search foods, and log meals into the daily diary.
- **Personalized Allergy Warnings:** Configure declared food allergies and intolerances to surface warnings when ingredients match or when ingredient/allergen details are incomplete or uncertain.
- **Onboarding & Goal Calibration:** Guided setup for fitness goals, activity level, daily calorie target, body profile metrics, allergies, and optional doctor connection.
- **Doctor Dashboard & Workflows:** Patients directory with adherence/alert filtering, clinical alerts triage, dietary protocols management, and clinician profile with enrollment code.
- **Admin Oversight:** Pending clinician approvals queue, approved clinicians directory, platform users management, and admin session controls.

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
```

---

## Screens & Routes Mapping

### Authentication & User Flow
| Screen | Flutter File (`lib/`) | Route / Navigation |
| :--- | :--- | :--- |
| Login | `screens/auth/login.dart` | `/login` |
| Sign Up | `screens/auth/sign_up.dart` | `/signup` |
| Home | `screens/user_screens/home_page.dart` | `/home` |
| Scanner | `screens/user_screens/scanner.dart` | `/scanner` |
| Analysis | `screens/user_screens/analysis_screen.dart` | `/analysis` |
| Food Search | `screens/user_screens/food_search.dart` | Modal Bottom Sheet |
| Diary | `screens/user_screens/diary_page.dart` | `/diary` |
| Statistics | `screens/user_screens/stats_page.dart` | `/stats` |
| Allergies | `screens/user_screens/allergies_page.dart` | `/allergies` |
| Allergy Alert | `screens/user_screens/allergy_alert_screen.dart` | `/allergy-alert` |
| Body Profile | `screens/user_screens/body_profile_page.dart` | `/body-profile` |
| Goal | `screens/user_screens/goal_page.dart` | `/goal` |
| Done | `screens/user_screens/done_page.dart` | `/done` |
| Connect Doctor | `screens/user_screens/connect_doctor_page.dart` | `/connect-doctor` |
| Profile | `screens/user_screens/profile_page.dart` | `/profile` |
| Role Placeholders | `screens/user_screens/role_placeholders.dart` | `/doctor/placeholder` & `/admin/placeholder` |

### Doctor Flow
| Screen | Flutter File (`lib/`) | Route / Navigation |
| :--- | :--- | :--- |
| Patients | `screens/doctor_screens/patients_page.dart` | `/doctor/patients` |
| Alerts | `screens/doctor_screens/alerts_page.dart` | `/doctor/alerts` |
| Protocols | `screens/doctor_screens/protocols_page.dart` | `/doctor/protocols` |
| Register | `screens/doctor_screens/register_page.dart` | `/doctor/register` |
| Targets Sheet | `screens/doctor_screens/targets_sheet.dart` | Modal Bottom Sheet |
| Doctor Profile | `screens/doctor_screens/doctor_profile_page.dart` | `/doctor/profile` |

### Admin Flow
| Screen | Flutter File (`lib/`) | Route / Navigation |
| :--- | :--- | :--- |
| Clinician Approvals | `screens/admin_screens/clinician_approvals_screen.dart` | Hosted inside `AdminShell` (tab 0) |
| Clinician Directory | `screens/admin_screens/clinician_directory_screen.dart` | `/admin/doctors` |
| Platform Users | `screens/admin_screens/platform_users_screen.dart` | `/admin/users` |
| Admin Profile | `screens/admin_screens/admin_profile_screen.dart` | `/admin/profile` |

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
3. **Run the application:**
   ```bash
   flutter run
   ```

---

## Download the App

**[⬇️ Download FoodLens for Android (APK)](https://github.com/MaHmOoD1122/FoodLens/releases/latest/download/FoodLens.apk)**

The download starts as soon as you tap the link. Open the file on your phone and allow the installation when Android asks.
