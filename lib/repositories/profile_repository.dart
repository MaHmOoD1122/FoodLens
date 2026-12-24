import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

/// Represents a row in `public.user_profiles` merged with optional extended columns.
class UserProfileRecord {
  final String userId;
  final bool noAllergies;
  final String goalTitle;
  final String activityLevel;
  final int calorieAdjust;
  final String sex;
  final double? heightCm;
  final double? weightKg;
  final int? age;
  final int? targetCalories;
  // Optional columns added by migration 20261222000001_profile_target_columns.sql
  final bool mealReminders;
  final int? proteinTargetG;
  final int? carbsTargetG;
  final int? fatsTargetG;
  final String? clinicalNote;
  final bool scannerMealGate;

  const UserProfileRecord({
    required this.userId,
    this.noAllergies = false,
    this.goalTitle = 'Maintain weight',
    this.activityLevel = 'Moderate',
    this.calorieAdjust = 0,
    this.sex = 'male',
    this.heightCm,
    this.weightKg,
    this.age,
    this.targetCalories,
    this.mealReminders = true,
    this.proteinTargetG,
    this.carbsTargetG,
    this.fatsTargetG,
    this.clinicalNote,
    this.scannerMealGate = false,
  });

  factory UserProfileRecord.fromJson(Map<String, dynamic> json) {
    return UserProfileRecord(
      userId: json['user_id']?.toString() ?? '',
      noAllergies: (json['no_allergies'] as bool?) ?? false,
      goalTitle: (json['goal_title'] as String?) ?? 'Maintain weight',
      activityLevel: (json['activity_level'] as String?) ?? 'Moderate',
      calorieAdjust: (json['calorie_adjust'] as num?)?.toInt() ?? 0,
      sex: (json['sex'] as String?) ?? 'male',
      heightCm: (json['height_cm'] as num?)?.toDouble(),
      weightKg: (json['weight_kg'] as num?)?.toDouble(),
      age: (json['age'] as num?)?.toInt(),
      targetCalories: (json['target_calories'] as num?)?.toInt(),
      mealReminders: (json['meal_reminders'] as bool?) ?? true,
      proteinTargetG: (json['protein_target_g'] as num?)?.toInt(),
      carbsTargetG: (json['carbs_target_g'] as num?)?.toInt(),
      fatsTargetG: (json['fats_target_g'] as num?)?.toInt(),
      clinicalNote: json['clinical_note'] as String?,
      scannerMealGate: (json['scanner_meal_gate'] as bool?) ?? false,
    );
  }
}

class ProfileRepository {
  ProfileRepository({SupabaseClient? client})
      : _client = client ?? SupabaseConfig.client;

  final SupabaseClient _client;

  Future<UserProfileRecord?> getProfile(String userId) async {
    final row = await _client
        .from('user_profiles')
        .select()
        .eq('user_id', userId)
        .maybeSingle();

    if (row == null) return null;
    return UserProfileRecord.fromJson(Map<String, dynamic>.from(row));
  }

  Future<UserProfileRecord> upsertProfile({
    required String userId,
    bool? noAllergies,
    String? goalTitle,
    String? activityLevel,
    int? calorieAdjust,
    String? sex,
    double? heightCm,
    double? weightKg,
    int? age,
    int? targetCalories,
    bool? mealReminders,
    int? proteinTargetG,
    int? carbsTargetG,
    int? fatsTargetG,
  }) async {
    final corePayload = <String, dynamic>{
      'user_id': userId,
      if (noAllergies != null) 'no_allergies': noAllergies,
      if (goalTitle != null) 'goal_title': goalTitle,
      if (activityLevel != null) 'activity_level': activityLevel,
      if (calorieAdjust != null) 'calorie_adjust': calorieAdjust,
      if (sex != null) 'sex': sex,
      if (heightCm != null) 'height_cm': heightCm,
      if (weightKg != null) 'weight_kg': weightKg,
      if (age != null) 'age': age,
      if (targetCalories != null) 'target_calories': targetCalories,
    };

    final extendedPayload = <String, dynamic>{
      ...corePayload,
      if (mealReminders != null) 'meal_reminders': mealReminders,
      if (proteinTargetG != null) 'protein_target_g': proteinTargetG,
      if (carbsTargetG != null) 'carbs_target_g': carbsTargetG,
      if (fatsTargetG != null) 'fats_target_g': fatsTargetG,
    };

    try {
      final row = await _client
          .from('user_profiles')
          .upsert(extendedPayload, onConflict: 'user_id')
          .select()
          .single();
      return UserProfileRecord.fromJson(Map<String, dynamic>.from(row));
    } on PostgrestException catch (e) {
      // Fallback gracefully if optional migration 20261222000001 has not been applied yet.
      if (e.code == 'PGRST204' || e.code == '42703') {
        final row = await _client
            .from('user_profiles')
            .upsert(corePayload, onConflict: 'user_id')
            .select()
            .single();
        return UserProfileRecord.fromJson(Map<String, dynamic>.from(row));
      }
      rethrow;
    }
  }

  Future<void> updateFullName({
    required String userId,
    required String fullName,
  }) async {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Full name cannot be empty.');
    }
    await _client
        .from('users')
        .update({'full_name': trimmed})
        .eq('user_id', userId);
  }

  Future<void> setMealReminders({
    required String userId,
    required bool enabled,
  }) async {
    try {
      await _client
          .from('user_profiles')
          .update({'meal_reminders': enabled})
          .eq('user_id', userId);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST204' || e.code == '42703') {
        throw StateError(
          'Meal reminders column is not installed yet. Apply migration 20261222000001_profile_target_columns.sql.',
        );
      }
      rethrow;
    }
  }
}
