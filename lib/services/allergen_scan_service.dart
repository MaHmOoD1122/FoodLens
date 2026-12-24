import '../config/supabase_config.dart';
import '../repositories/allergy_repository.dart';
import '../repositories/food_repository.dart';
import 'ai_scan_service.dart';

class ScannedMealData {
  const ScannedMealData({
    required this.id,
    this.mealId,
    required this.dishName,
    required this.mealName,
    required this.mealType,
    required this.imageAsset,
    this.matchPercent,
    this.accuracy,
    this.portionGrams,
    this.calories,
    this.proteinG,
    this.carbsG,
    this.fatsG,
    this.isEstimate = false,
    this.mayContainAllergens = const [],
    required this.ingredients,
    required this.insight,
  });

  final String id;
  final int? mealId;
  final String dishName;
  final String mealName;
  final String mealType;
  final String imageAsset;
  final double? matchPercent;
  final int? accuracy;
  final int? portionGrams;
  final int? calories;
  final int? proteinG;
  final int? carbsG;
  final int? fatsG;
  final bool isEstimate;
  final List<String> mayContainAllergens;
  final List<String> ingredients;
  final String insight;
}

class ScanEvaluationResult {
  const ScanEvaluationResult({
    this.scanId,
    required this.meal,
    required this.matchedAllergens,
    required this.criticalIngredients,
    required this.profileNote,
  });

  final int? scanId;
  final ScannedMealData meal;
  final List<String> matchedAllergens;
  final List<String> criticalIngredients;
  final String profileNote;

  bool get hasAllergyConflict => matchedAllergens.isNotEmpty;
}

/// Evaluates meals against the authenticated user's REAL `user_allergies` in Supabase.
///
/// NOTE: AI image recognition is intentionally NOT implemented here.
/// Connect the real AI model later by passing a [FoodRecognitionProvider] to
/// [setAiProvider]. Calling [evaluateScan] without a real model throws
/// [AiModelUnavailableException] instead of returning fabricated predictions.
class AllergenScanService {
  AllergenScanService({
    AllergyRepository? allergyRepository,
    FoodRepository? foodRepository,
    FoodScanRepository? foodScanRepository,
  })  : _allergyRepository = allergyRepository ?? AllergyRepository(),
        _foodRepository = foodRepository ?? FoodRepository(),
        _foodScanRepository = foodScanRepository ??
            FoodScanRepository(allergyRepository: allergyRepository);

  final AllergyRepository _allergyRepository;
  final FoodRepository _foodRepository;
  final FoodScanRepository _foodScanRepository;

  bool get isAiModelConnected => _foodScanRepository.isAiModelConnected;

  void setAiProvider(FoodRecognitionProvider provider) {
    _foodScanRepository.setProvider(provider);
  }

  Future<ScanEvaluationResult> evaluateScan({String? imagePath}) async {
    final userId = SupabaseConfig.currentUserId;
    if (userId == null) {
      throw StateError('Please log in before scanning a meal.');
    }
    if (!isAiModelConnected) {
      throw const AiModelUnavailableException();
    }

    final userAllergies = await _allergyRepository.getUserAllergies(userId);
    final scanId = await _foodScanRepository.runAndPersistScan(
      userId: userId,
      imagePath: imagePath ?? '',
    );

    final history = await _foodScanRepository.getUserScanHistory(userId);
    final saved = history.firstWhere(
      (s) => (s['scan_id'] as num?)?.toInt() == scanId,
      orElse: () => <String, dynamic>{},
    );

    final ingredients = (saved['scan_ingredients'] as List? ?? const [])
        .map((e) => ((e as Map)['ingredient_name'] as String?) ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    final criticalIngredients = (saved['scan_ingredients'] as List? ?? const [])
        .where((e) => (e as Map)['is_critical'] == true)
        .map((e) => ((e as Map)['ingredient_name'] as String?) ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    final matchedAllergens =
        (saved['scan_allergen_matches'] as List? ?? const [])
            .map((e) => ((e as Map)['allergens'] as Map?)?['allergen_name'])
            .whereType<String>()
            .toList();

    final meal = ScannedMealData(
      id: 'scan_$scanId',
      mealId: (saved['meal_id'] as num?)?.toInt(),
      dishName: (saved['scanned_food_name'] as String?) ?? 'Scanned Meal',
      mealName: (saved['scanned_food_name'] as String?) ?? 'Scanned Meal',
      mealType: 'AI Scan',
      imageAsset: (saved['image_path'] as String?) ?? '',
      matchPercent: (saved['match_percent'] as num?)?.toDouble(),
      accuracy: (saved['accuracy_percent'] as num?)?.round(),
      portionGrams: (saved['portion_grams'] as num?)?.round(),
      calories: (saved['calories'] as num?)?.round(),
      proteinG: (saved['protein_g'] as num?)?.round(),
      carbsG: (saved['carbs_g'] as num?)?.round(),
      fatsG: (saved['fats_g'] as num?)?.round(),
      ingredients: ingredients,
      insight: (saved['insight'] as String?) ?? '',
    );

    final profileNote = userAllergies.isEmpty
        ? 'No Allergies Configured'
        : 'Allergies: ${userAllergies.map((a) => a.allergenName).join(', ')}';

    return ScanEvaluationResult(
      scanId: scanId,
      meal: meal,
      matchedAllergens: matchedAllergens,
      criticalIngredients: criticalIngredients,
      profileNote: profileNote,
    );
  }

  /// Evaluates a database-backed meal or food item against the user's real allergies.
  /// Never fabricates nutritional data — nullable metrics stay null if unverified.
  Future<ScanEvaluationResult> evaluateMealFromDatabase({
    required String name,
    int? mealId,
    int? calories,
    int? portionGrams,
    int? proteinG,
    int? carbsG,
    int? fatsG,
    bool isEstimate = false,
    List<String> knownAllergens = const [],
    List<String> ingredients = const [],
    String mealType = 'Database Item',
    String imageAsset = '',
    String insight = '',
  }) async {
    final userId = SupabaseConfig.currentUserId;
    List<UserAllergyRecord> userAllergies = const [];
    if (userId != null) {
      userAllergies = await _allergyRepository.getUserAllergies(userId);
    }

    // If a mealId was provided, enrich with DB ingredients & allergens.
    final resolvedAllergens = <String>{...knownAllergens};
    final resolvedIngredients = <String>[...ingredients];
    if (mealId != null && (resolvedAllergens.isEmpty || resolvedIngredients.isEmpty)) {
      final rows = await _foodRepository.getMealAllergens(mealId);
      for (final row in rows) {
        final ing = row['ingredients'] as Map?;
        if (ing == null) continue;
        final ingName = ing['ingredient_name'] as String?;
        if (ingName != null && ingName.isNotEmpty && !resolvedIngredients.contains(ingName)) {
          resolvedIngredients.add(ingName);
        }
        final ias = ing['ingredient_allergens'] as List? ?? const [];
        for (final ia in ias) {
          final a = (ia as Map)['allergens'] as Map?;
          final aName = a?['allergen_name'] as String?;
          if (aName != null && aName.isNotEmpty) {
            resolvedAllergens.add(aName);
          }
        }
      }
    }

    final matchedAllergens = <String>[];
    final criticalIngredients = <String>[];

    for (final userAllergy in userAllergies) {
      final target = userAllergy.allergenName.trim().toLowerCase();
      if (target.isEmpty) continue;

      final directHit = resolvedAllergens.any(
        (a) => a.trim().toLowerCase() == target || a.toLowerCase().contains(target),
      );
      final textHit = [name, ...resolvedIngredients].where((t) {
        final lower = t.toLowerCase();
        return lower.contains(target);
      }).toList();

      if (directHit || textHit.isNotEmpty) {
        if (!matchedAllergens.contains(userAllergy.allergenName)) {
          matchedAllergens.add(userAllergy.allergenName);
        }
        for (final hit in textHit) {
          if (!criticalIngredients.contains(hit)) {
            criticalIngredients.add(hit);
          }
        }
      }
    }

    final profileNote = userAllergies.isEmpty
        ? 'No Allergies Configured'
        : 'Allergies: ${userAllergies.map((a) => a.allergenName).join(', ')}';

    final meal = ScannedMealData(
      id: mealId != null ? 'meal_$mealId' : 'db_${name.hashCode}',
      mealId: mealId,
      dishName: name,
      mealName: name,
      mealType: mealType,
      imageAsset: imageAsset,
      portionGrams: portionGrams,
      calories: calories,
      proteinG: proteinG,
      carbsG: carbsG,
      fatsG: fatsG,
      isEstimate: isEstimate,
      mayContainAllergens: resolvedAllergens.toList(),
      ingredients: resolvedIngredients,
      insight: insight.isNotEmpty
          ? insight
          : (calories == null
              ? 'Nutritional values for this item are not available in the database yet.'
              : (isEstimate
                  ? 'Estimated typical serving values loaded from the Food Lens database.'
                  : 'Nutritional information loaded from the Food Lens database.')),
    );

    return ScanEvaluationResult(
      meal: meal,
      matchedAllergens: matchedAllergens,
      criticalIngredients: criticalIngredients,
      profileNote: profileNote,
    );
  }
}
