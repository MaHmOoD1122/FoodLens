import 'dart:typed_data';

import 'api_service.dart';

List<String> _strings(Object? value) =>
    (value as List? ?? const []).map((e) => e.toString()).toList();

int _int(Object? value, [int fallback = 0]) =>
    (value as num?)?.round() ?? fallback;

class ScannedMealData {
  const ScannedMealData({
    required this.id,
    required this.dishName,
    required this.mealName,
    required this.mealType,
    required this.matchPercent,
    required this.accuracy,
    required this.portionGrams,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
    required this.typicalAllergens,
    required this.isNutritionEstimate,
    required this.insight,
  });

  final String id;
  final String dishName;
  final String mealName;
  final String mealType;

  /// AI confidence in percent. 0 means the food was picked from the search.
  final double matchPercent;
  final int accuracy;
  final int portionGrams;
  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatsG;
  final List<String> typicalAllergens;
  final bool isNutritionEstimate;
  final String insight;

  factory ScannedMealData.fromJson(Map<String, dynamic> json) {
    final name =
        (json['dishName'] ?? json['name'] ?? 'Unknown Dish') as String;
    final parts = [
      json['mayContainText'] as String? ?? '',
      if (json['isNutritionEstimate'] == true)
        'Nutrition values are standard-serving estimates.',
    ].where((s) => s.isNotEmpty);
    return ScannedMealData(
      id: (json['id'] ?? json['label'] ?? '').toString(),
      dishName: name,
      mealName: json['mealName'] as String? ?? name,
      mealType: json['mealType'] as String? ?? 'General Meal',
      matchPercent: (json['matchPercent'] as num?)?.toDouble() ?? 0,
      accuracy: _int(json['accuracy']),
      portionGrams: _int(json['portionGrams'], 250),
      calories: _int(json['calories']),
      proteinG: _int(json['proteinG']),
      carbsG: _int(json['carbsG']),
      fatsG: _int(json['fatsG']),
      typicalAllergens: _strings(json['typicalAllergens']),
      isNutritionEstimate: json['isNutritionEstimate'] == true,
      insight: parts.join(' '),
    );
  }
}

/// One dish, checked against the user's allergies by the backend.
class ScanEvaluationResult {
  const ScanEvaluationResult({
    required this.meal,
    required this.matchedAllergens,
    required this.criticalIngredients,
    required this.profileNote,
  });

  final ScannedMealData meal;
  final List<String> matchedAllergens;
  final List<String> criticalIngredients;
  final String profileNote;

  bool get hasAllergyConflict => matchedAllergens.isNotEmpty;
}

/// The AI's top guesses for one photo. The user confirms one of them.
class MealScanResult {
  const MealScanResult({
    required this.scanId,
    required this.imageUrl,
    required this.lowConfidence,
    required this.disclaimer,
    required this.candidates,
  });

  final String scanId;
  final String? imageUrl;
  final bool lowConfidence;
  final String disclaimer;
  final List<ScanEvaluationResult> candidates;

  factory MealScanResult.fromJson(Map<String, dynamic> json) {
    final note = json['profileNote'] as String? ?? '';
    return MealScanResult(
      scanId: json['scanId'] as String? ?? '',
      imageUrl: json['imageUrl'] as String?,
      lowConfidence: json['lowConfidence'] == true,
      disclaimer: json['disclaimer'] as String? ?? '',
      candidates: [
        for (final raw in json['predictions'] as List? ?? const [])
          _candidate(Map<String, dynamic>.from(raw as Map), note),
      ],
    );
  }

  static ScanEvaluationResult _candidate(
    Map<String, dynamic> json,
    String note,
  ) {
    final meal = ScannedMealData.fromJson(json);
    return ScanEvaluationResult(
      meal: meal,
      matchedAllergens: _strings(json['matchedAllergens']),
      criticalIngredients: meal.typicalAllergens,
      profileNote: note,
    );
  }
}

class AllergenScanService {
  AllergenScanService({ApiService? api}) : _api = api ?? ApiService.instance;

  final ApiService _api;

  /// Sends the photo to the backend, which asks the AI model.
  Future<MealScanResult> evaluateScan(Uint8List imageBytes) async {
    final json = await _api.uploadImage('/api/ai/analyze-meal', imageBytes);
    final result = MealScanResult.fromJson(json);
    if (result.candidates.isEmpty) {
      throw const ApiException(503, 'No dish was recognized in this photo.');
    }
    return result;
  }

  /// Checks a food that was picked from the search list.
  Future<ScanEvaluationResult> evaluateCustomFood({
    required String name,
    required int calories,
    String? label,
    int portionGrams = 250,
  }) async {
    final json = await _api.post(
      '/api/ai/evaluate-food',
      body: {
        'name': name,
        'calories': calories,
        'portionGrams': portionGrams,
        if (label != null) 'label': label,
      },
    );
    final meal = ScannedMealData.fromJson(
      Map<String, dynamic>.from(json['meal'] as Map? ?? const {}),
    );
    final triggers = _strings(json['matchedTriggers']);
    return ScanEvaluationResult(
      meal: meal,
      matchedAllergens: _strings(json['matchedAllergens']),
      criticalIngredients: triggers.isNotEmpty
          ? triggers
          : meal.typicalAllergens,
      profileNote: json['profileNote'] as String? ?? '',
    );
  }
}
