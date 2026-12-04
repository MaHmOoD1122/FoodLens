FoodLensFoodLens is a cross-platform nutrition tracking, meal scanning, and allergen-awareness mobile application built with Flutter, designed to support Clients / Patients, Verified Doctors / Clinicians, and Administrators with role-based access and controlled data sharing.Note: This repository reflects the mobile application implementation and documented architecture. Certain AI/computer vision, clinical workflow, and backend authorization features described in the project documentation represent target capabilities and planned integrations beyond the initial mock/local state.OverviewMany individuals struggle to monitor daily nutritional intake around fitness goals (weight loss, maintenance, or muscle gain) while checking meals against personal food allergies. At the same time, clinicians supporting multiple clients need structured visibility into shared records and recommendations without unauthorized access to unrelated patient data.FoodLens brings these workflows into a single application with role separation across three user types:Client / Patient: Scan or log meals, view estimated calories and macros, manage body profile, goals, and allergies, connect with a verified doctor, and track daily/weekly progress.Verified Doctor / Clinician: Manage consenting linked patients, monitor clinical alerts and adherence, create and assign dietary protocols, and view clinic enrollment details.Administrator: Review and approve or reject doctor registrations, browse the clinician directory, and oversee platform users and connection status.Key FeaturesMeal Scanning & Nutrition Breakdown: Capture or select a meal photo, inspect estimated calories, portion size, and macronutrients, search foods, and log meals into the daily diary.Personalized Allergy Warnings: Configure declared food allergies and intolerances to surface warnings when ingredients match or when ingredient/allergen details are incomplete or uncertain.Onboarding & Goal Calibration: Guided setup for fitness goals, activity level, daily calorie target, body profile metrics, allergies, and optional doctor connection.Doctor Dashboard & Workflows: Patients directory with adherence/alert filtering, clinical alerts triage, dietary protocols management, and clinician profile with enrollment code.Admin Oversight: Pending clinician approvals queue, approved clinicians directory, platform users management, and admin session controls.Project Structurelib/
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
Screens & Routes MappingAuthentication & User FlowScreenFlutter File (lib/)Route / NavigationLoginscreens/auth/login.dart/loginSign Upscreens/auth/sign_up.dart/signupHomescreens/user_screens/home_page.dart/homeScannerscreens/user_screens/scanner.dart/scannerAnalysisscreens/user_screens/analysis_screen.dart/analysisFood Searchscreens/user_screens/food_search.dartModal Bottom SheetDiaryscreens/user_screens/diary_page.dart/diaryStatisticsscreens/user_screens/stats_page.dart/statsAllergiesscreens/user_screens/allergies_page.dart/allergiesAllergy Alertscreens/user_screens/allergy_alert_screen.dart/allergy-alertBody Profilescreens/user_screens/body_profile_page.dart/body-profileGoalscreens/user_screens/goal_page.dart/goalDonescreens/user_screens/done_page.dart/doneConnect Doctorscreens/user_screens/connect_doctor_page.dart/connect-doctorProfilescreens/user_screens/profile_page.dart/profileRole Placeholdersscreens/user_screens/role_placeholders.dart/doctor/placeholder & /admin/placeholderDoctor FlowScreenFlutter File (lib/)Route / NavigationPatientsscreens/doctor_screens/patients_page.dart/doctor/patientsAlertsscreens/doctor_screens/alerts_page.dart/doctor/alertsProtocolsscreens/doctor_screens/protocols_page.dart/doctor/protocolsRegisterscreens/doctor_screens/register_page.dart/doctor/registerTargets Sheetscreens/doctor_screens/targets_sheet.dartModal Bottom SheetDoctor Profilescreens/doctor_screens/doctor_profile_page.dart/doctor/profileAdmin FlowScreenFlutter File (lib/)Route / NavigationClinician Approvalsscreens/admin_screens/clinician_approvals_screen.dartHosted inside AdminShell (tab 0)Clinician Directoryscreens/admin_screens/clinician_directory_screen.dart/admin/doctorsPlatform Usersscreens/admin_screens/platform_users_screen.dart/admin/usersAdmin Profilescreens/admin_screens/admin_profile_screen.dart/admin/profileGetting StartedClone the repository:git clone https://github.com/MaHmOoD1122/FoodLens.git
cd FoodLens
Install dependencies:flutter pub get
Run the application:flutter run
