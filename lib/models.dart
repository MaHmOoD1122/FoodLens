import 'package:flutter/material.dart';

import 'repositories/doctor_repository.dart';

enum Sex { male, female, neutral }

class Allergen {
  final int? id;
  final String name;
  final String note;
  final IconData icon;
  final bool highAlert;

  const Allergen(
    this.name,
    this.note,
    this.icon, {
    this.id,
    this.highAlert = false,
  });
}

class GoalOption {
  final String title, subtitle;
  final IconData icon;
  final Color color;
  final int calorieDelta;

  const GoalOption(
    this.title,
    this.subtitle,
    this.icon,
    this.color,
    this.calorieDelta,
  );
}

class ActivityLevel {
  final String label;
  final double factor;

  const ActivityLevel(this.label, this.factor);
}

class Doctor {
  final String? id;
  final String name, org, title;
  final String code;
  final String specialty;
  final String licenseNumber;
  final String approvalStatus; // 'pending' | 'approved' | 'rejected'
  final String accountStatus; // 'active' | 'suspended'

  const Doctor(
    this.name,
    this.org,
    this.title, {
    this.id,
    this.code = '',
    this.specialty = 'Clinical Nutrition',
    this.licenseNumber = '',
    this.approvalStatus = 'approved',
    this.accountStatus = 'active',
  });

  factory Doctor.fromClinicInfo(ClinicDoctorInfo info) => Doctor(
        info.fullName,
        info.organization,
        info.professionalTitle,
        id: info.doctorId,
        code: info.clinicCode,
        specialty: info.specialty,
        approvalStatus: 'approved',
        accountStatus: info.status,
      );
}

const allergens = [
  Allergen('Peanuts', 'High alert', Icons.spa, highAlert: true),
  Allergen('Tree Nuts', 'High alert', Icons.park, highAlert: true),
  Allergen('Dairy', 'Lactose', Icons.local_drink),
  Allergen('Gluten', 'Wheat', Icons.bakery_dining),
  Allergen('Shellfish', 'High alert', Icons.set_meal, highAlert: true),
  Allergen('Eggs', 'All types', Icons.egg),
  Allergen('Soy', 'Legumes', Icons.grass),
  Allergen('Fish', 'Seafood', Icons.phishing),
  Allergen('Sesame', 'Seeds & oils', Icons.circle_outlined),
  Allergen('Lupin', 'Legume', Icons.eco_outlined),
];

IconData iconForAllergen(String name) {
  final lower = name.trim().toLowerCase();
  for (final a in allergens) {
    if (a.name.toLowerCase() == lower) return a.icon;
  }
  if (lower.contains('nut')) return Icons.park;
  if (lower.contains('milk') || lower.contains('dairy')) {
    return Icons.local_drink;
  }
  if (lower.contains('wheat') || lower.contains('gluten')) {
    return Icons.bakery_dining;
  }
  if (lower.contains('shell') || lower.contains('shrimp')) {
    return Icons.set_meal;
  }
  if (lower.contains('fish') || lower.contains('seafood')) {
    return Icons.phishing;
  }
  if (lower.contains('egg')) return Icons.egg;
  if (lower.contains('soy') || lower.contains('lupin')) return Icons.grass;
  return Icons.warning_amber_rounded;
}

const goals = [
  GoalOption(
    'Lose weight',
    'Gentle calorie deficit',
    Icons.trending_down,
    Colors.green,
    -500,
  ),
  GoalOption(
    'Maintain weight',
    'Stay balanced and healthy',
    Icons.balance,
    Colors.indigo,
    0,
  ),
  GoalOption(
    'Build muscle',
    'High protein surplus',
    Icons.trending_up,
    Colors.deepOrange,
    300,
  ),
];

const activityLevels = [
  ActivityLevel('Light', 1.375),
  ActivityLevel('Moderate', 1.55),
  ActivityLevel('Very active', 1.725),
];

/// Looks up an approved, active doctor in Supabase by clinic code.
/// Returns `null` if not found or if the user is not yet authenticated.
Future<Doctor?> findClinic(String code) async {
  final trimmed = code.trim().toUpperCase();
  if (trimmed.isEmpty) return null;
  final info = await DoctorRepository().lookupDoctorByClinicCode(trimmed);
  return info == null ? null : Doctor.fromClinicInfo(info);
}

class OnboardingData {
  String fullName = '';
  String email = '';
  String password = '';

  final Set<String> allergies = {};
  bool noAllergies = false;
  GoalOption goal = goals[0];
  ActivityLevel activity = activityLevels[1];
  int calorieAdjust = 0;
  Sex sex = Sex.male;
  double heightCm = 175;
  double weightKg = 74.5;
  int age = 28;
  Doctor? doctor;
  String? pendingDoctorCode;

  int get targetCalories {
    final s = switch (sex) {
      Sex.male => 5,
      Sex.female => -161,
      Sex.neutral => -78,
    };
    final bmr = 10 * weightKg + 6.25 * heightCm - 5 * age + s;
    return (bmr * activity.factor + goal.calorieDelta + calorieAdjust).round();
  }
}

class AppUser {
  final String id;
  final String? publicId;
  final String fullName;
  final String email;
  final String role; // 'user' | 'doctor' | 'admin'
  final String? doctorApplicationStatus; // 'pending' | 'approved' | 'rejected' | null
  final String approvalStatus; // 'pending' | 'approved' | 'rejected'
  final bool needsDoctorVerification;
  final String accountStatus; // 'active' | 'suspended'
  final String? clinicCode;
  final String? org;
  final String? specialty;
  final String? professionalTitle;
  final String? licenseNumber;
  final List<String> allergies;
  final bool noAllergies;
  final String goalTitle;
  final String activityLabel;
  final int calorieAdjust;
  final String sex;
  final double heightCm;
  final double weightKg;
  final int age;
  final int targetCalories;
  final int? storedProteinTargetG;
  final int? storedCarbsTargetG;
  final int? storedFatsTargetG;
  final bool mealReminders;
  final String? clinicalNote;
  final bool scannerMealGate;
  final String? doctorCode;
  final String? doctorName;

  const AppUser({
    required this.id,
    this.publicId,
    required this.fullName,
    required this.email,
    required this.role,
    this.doctorApplicationStatus,
    this.approvalStatus = 'approved',
    this.needsDoctorVerification = false,
    this.accountStatus = 'active',
    this.clinicCode,
    this.org,
    this.specialty,
    this.professionalTitle,
    this.licenseNumber,
    this.allergies = const [],
    this.noAllergies = true,
    this.goalTitle = 'Maintain weight',
    this.activityLabel = 'Moderate',
    this.calorieAdjust = 0,
    this.sex = 'male',
    this.heightCm = 175.0,
    this.weightKg = 70.0,
    this.age = 25,
    this.targetCalories = 2000,
    this.storedProteinTargetG,
    this.storedCarbsTargetG,
    this.storedFatsTargetG,
    this.mealReminders = true,
    this.clinicalNote,
    this.scannerMealGate = false,
    this.doctorCode,
    this.doctorName,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final role = (json['role'] as String?) ?? 'user';
    final appStatus = json['doctorApplicationStatus'] as String?;
    return AppUser(
      id: (json['id'] ?? '').toString(),
      publicId: json['publicId'] as String?,
      fullName: (json['fullName'] as String?) ?? 'User',
      email: (json['email'] as String?) ?? '',
      role: role,
      doctorApplicationStatus: appStatus,
      approvalStatus: (json['approvalStatus'] as String?) ??
          appStatus ??
          (role == 'doctor' ? 'pending' : 'approved'),
      needsDoctorVerification:
          (json['needsDoctorVerification'] as bool?) ?? false,
      accountStatus: (json['accountStatus'] as String?) ?? 'active',
      clinicCode: json['clinicCode'] as String?,
      org: (json['org'] ?? json['organization']) as String?,
      specialty: json['specialty'] as String?,
      professionalTitle:
          (json['professionalTitle'] ?? json['title']) as String?,
      licenseNumber: json['licenseNumber'] as String?,
      allergies: List<String>.from(json['allergies'] ?? const []),
      noAllergies: (json['noAllergies'] as bool?) ?? true,
      goalTitle: (json['goalTitle'] as String?) ?? 'Maintain weight',
      activityLabel:
          (json['activityLabel'] ?? json['activity_level']) as String? ??
              'Moderate',
      calorieAdjust: (json['calorieAdjust'] as num?)?.toInt() ?? 0,
      sex: (json['sex'] as String?) ?? 'male',
      heightCm: (json['heightCm'] as num?)?.toDouble() ?? 175.0,
      weightKg: (json['weightKg'] as num?)?.toDouble() ?? 70.0,
      age: (json['age'] as num?)?.toInt() ?? 25,
      targetCalories: (json['targetCalories'] as num?)?.toInt() ?? 2000,
      storedProteinTargetG: (json['proteinTargetG'] as num?)?.toInt(),
      storedCarbsTargetG: (json['carbsTargetG'] as num?)?.toInt(),
      storedFatsTargetG: (json['fatsTargetG'] as num?)?.toInt(),
      mealReminders: (json['mealReminders'] as bool?) ?? true,
      clinicalNote: json['clinicalNote'] as String?,
      scannerMealGate: (json['scannerMealGate'] as bool?) ?? false,
      doctorCode: json['doctorCode'] as String?,
      doctorName: json['doctorName'] as String?,
    );
  }

  bool get isAdmin => role == 'admin';
  bool get isDoctor => role == 'doctor';
  bool get isUser => role == 'user';
  bool get isPendingDoctor =>
      (isDoctor && approvalStatus == 'pending') ||
      doctorApplicationStatus == 'pending';
  bool get isRejectedDoctor =>
      (isDoctor && approvalStatus == 'rejected') ||
      doctorApplicationStatus == 'rejected';
  bool get isApprovedDoctor => isDoctor && approvalStatus == 'approved';
  bool get isSuspended => accountStatus == 'suspended';

  String get firstName {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return 'User';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  double get bmi {
    final hMeters = heightCm / 100;
    if (hMeters <= 0) return 0;
    return weightKg / (hMeters * hMeters);
  }

  String get bmiLabel {
    final b = bmi;
    if (b < 18.5) return 'Underweight';
    if (b < 25) return 'Healthy';
    if (b < 30) return 'Overweight';
    return 'Obese';
  }

  int get proteinTargetG =>
      storedProteinTargetG ?? ((targetCalories * 0.30) / 4).round();
  int get carbsTargetG =>
      storedCarbsTargetG ?? ((targetCalories * 0.45) / 4).round();
  int get fatsTargetG =>
      storedFatsTargetG ?? ((targetCalories * 0.25) / 9).round();
}
