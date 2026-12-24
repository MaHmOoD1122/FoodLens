import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

class MealDiaryRecord {
  final int diaryId;
  final String userId;
  final int? scanId;
  final int? mealId;
  final String title;
  final String mealType;
  final DateTime consumedAt;
  final double? portionGrams;
  final double? calories;
  final double? proteinG;
  final double? carbsG;
  final double? fatsG;
  final bool allergyWarning;
  final String? imagePath;

  const MealDiaryRecord({
    required this.diaryId,
    required this.userId,
    this.scanId,
    this.mealId,
    required this.title,
    this.mealType = 'Meal',
    required this.consumedAt,
    this.portionGrams,
    this.calories,
    this.proteinG,
    this.carbsG,
    this.fatsG,
    this.allergyWarning = false,
    this.imagePath,
  });

  factory MealDiaryRecord.fromJson(Map<String, dynamic> json) {
    return MealDiaryRecord(
      diaryId: (json['diary_id'] as num).toInt(),
      userId: json['user_id']?.toString() ?? '',
      scanId: (json['scan_id'] as num?)?.toInt(),
      mealId: (json['meal_id'] as num?)?.toInt(),
      title: (json['title'] as String?) ?? 'Meal',
      mealType: (json['meal_type'] as String?) ?? 'Meal',
      consumedAt: DateTime.tryParse(json['consumed_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      portionGrams: (json['portion_grams'] as num?)?.toDouble(),
      calories: (json['calories'] as num?)?.toDouble(),
      proteinG: (json['protein_g'] as num?)?.toDouble(),
      carbsG: (json['carbs_g'] as num?)?.toDouble(),
      fatsG: (json['fats_g'] as num?)?.toDouble(),
      allergyWarning: (json['allergy_warning'] as bool?) ?? false,
      imagePath: json['image_path'] as String?,
    );
  }
}

class MealDiaryRepository {
  MealDiaryRepository({SupabaseClient? client})
      : _client = client ?? SupabaseConfig.client;

  final SupabaseClient _client;

  static const Set<String> allowedMealTypes = {
    'Breakfast',
    'Lunch',
    'Dinner',
    'Snack',
    'Meal',
  };

  /// Normalizes free-form meal types (e.g. 'Database Meal', 'AI Scan',
  /// 'Food Item') to the canonical values accepted by `meal_diary.meal_type`.
  static String normalizeMealType(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return 'Meal';
    final lower = trimmed.toLowerCase();
    for (final allowed in allowedMealTypes) {
      if (allowed.toLowerCase() == lower) {
        return allowed;
      }
    }
    if (lower.contains('breakfast')) return 'Breakfast';
    if (lower.contains('lunch')) return 'Lunch';
    if (lower.contains('dinner')) return 'Dinner';
    if (lower.contains('snack')) return 'Snack';
    return 'Meal';
  }

  Future<List<MealDiaryRecord>> getEntriesForUser({
    required String userId,
    DateTime? from,
    DateTime? to,
    int limit = 200,
  }) async {
    var query = _client
        .from('meal_diary')
        .select()
        .eq('user_id', userId);

    if (from != null) {
      query = query.gte('consumed_at', from.toUtc().toIso8601String());
    }
    if (to != null) {
      query = query.lt('consumed_at', to.toUtc().toIso8601String());
    }

    final rows = await query
        .order('consumed_at', ascending: false)
        .limit(limit);

    return (rows as List)
        .map(
          (r) => MealDiaryRecord.fromJson(Map<String, dynamic>.from(r as Map)),
        )
        .toList();
  }

  Future<MealDiaryRecord> createEntry({
    required String userId,
    int? scanId,
    int? mealId,
    required String title,
    String mealType = 'Meal',
    DateTime? consumedAt,
    double? portionGrams,
    double? calories,
    double? proteinG,
    double? carbsG,
    double? fatsG,
    bool allergyWarning = false,
    String? imagePath,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError('Meal title cannot be empty.');
    }

    final authUid = _client.auth.currentUser?.id;
    final effectiveUserId =
        (authUid != null && authUid.isNotEmpty) ? authUid : userId.trim();
    if (effectiveUserId.isEmpty) {
      throw StateError('You must be signed in to log a meal.');
    }

    final safeCalories = calories != null && calories > 0 ? calories : null;
    final safePortion =
        portionGrams != null && portionGrams > 0 ? portionGrams : null;
    final safeProtein = proteinG != null && proteinG >= 0 ? proteinG : null;
    final safeCarbs = carbsG != null && carbsG >= 0 ? carbsG : null;
    final safeFats = fatsG != null && fatsG >= 0 ? fatsG : null;
    final cleanImage = imagePath?.trim();

    final row = await _client
        .from('meal_diary')
        .insert({
          'user_id': effectiveUserId,
          if (scanId != null) 'scan_id': scanId,
          if (mealId != null) 'meal_id': mealId,
          'title': cleanTitle,
          'meal_type': normalizeMealType(mealType),
          'consumed_at': (consumedAt ?? DateTime.now()).toUtc().toIso8601String(),
          if (safePortion != null) 'portion_grams': safePortion,
          if (safeCalories != null) 'calories': safeCalories,
          if (safeProtein != null) 'protein_g': safeProtein,
          if (safeCarbs != null) 'carbs_g': safeCarbs,
          if (safeFats != null) 'fats_g': safeFats,
          'allergy_warning': allergyWarning,
          if (cleanImage != null && cleanImage.isNotEmpty)
            'image_path': cleanImage,
        })
        .select()
        .single();

    return MealDiaryRecord.fromJson(Map<String, dynamic>.from(row));
  }

  Future<MealDiaryRecord> updateEntry({
    required int diaryId,
    required String userId,
    String? title,
    String? mealType,
    DateTime? consumedAt,
    double? portionGrams,
    double? calories,
    double? proteinG,
    double? carbsG,
    double? fatsG,
    bool? allergyWarning,
  }) async {
    final payload = <String, dynamic>{
      if (title != null) 'title': title.trim(),
      if (mealType != null) 'meal_type': normalizeMealType(mealType),
      if (consumedAt != null) 'consumed_at': consumedAt.toUtc().toIso8601String(),
      if (portionGrams != null) 'portion_grams': portionGrams,
      if (calories != null) 'calories': calories,
      if (proteinG != null) 'protein_g': proteinG,
      if (carbsG != null) 'carbs_g': carbsG,
      if (fatsG != null) 'fats_g': fatsG,
      if (allergyWarning != null) 'allergy_warning': allergyWarning,
    };

    final row = await _client
        .from('meal_diary')
        .update(payload)
        .eq('diary_id', diaryId)
        .eq('user_id', userId)
        .select()
        .single();

    return MealDiaryRecord.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteEntry({
    required int diaryId,
    required String userId,
  }) async {
    await _client
        .from('meal_diary')
        .delete()
        .eq('diary_id', diaryId)
        .eq('user_id', userId);
  }
}
