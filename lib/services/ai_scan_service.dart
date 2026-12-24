import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../repositories/allergy_repository.dart';

/// Thrown when no real AI Food Recognition model has been connected yet.
class AiModelUnavailableException implements Exception {
  final String message;

  const AiModelUnavailableException([
    this.message =
        'AI food recognition is not connected yet. You can search and log meals from the Food Lens database instead.',
  ]);

  @override
  String toString() => message;
}

/// Predicted ingredient produced by the future real AI food model.
class AiPredictedIngredient {
  final String name;
  final bool isCritical;

  const AiPredictedIngredient({
    required this.name,
    this.isCritical = false,
  });
}

/// Standardized prediction contract that the future AI food model will return.
///
/// Do NOT populate this with hardcoded/fabricated predictions in production.
class AiPredictionResult {
  final int? matchedMealId;
  final String scannedFoodName;
  final String? imagePath;
  final double? matchPercent;
  final double? accuracyPercent;
  final double? portionGrams;
  final double? calories;
  final double? proteinG;
  final double? carbsG;
  final double? fatsG;
  final String? insight;
  final List<AiPredictedIngredient> ingredients;
  final List<int> matchedAllergenIds;

  const AiPredictionResult({
    this.matchedMealId,
    required this.scannedFoodName,
    this.imagePath,
    this.matchPercent,
    this.accuracyPercent,
    this.portionGrams,
    this.calories,
    this.proteinG,
    this.carbsG,
    this.fatsG,
    this.insight,
    this.ingredients = const [],
    this.matchedAllergenIds = const [],
  });
}

/// Abstract interface that the real AI food modeling team will implement later.
///
/// Register a concrete implementation via [FoodScanRepository.setProvider].
abstract class FoodRecognitionProvider {
  bool get isAvailable;

  Future<AiPredictionResult> analyzeImage({
    required String imagePath,
    required List<String> userAllergens,
  });
}

/// Default placeholder provider used while the real AI food model is under development.
class UnconfiguredFoodRecognitionProvider implements FoodRecognitionProvider {
  const UnconfiguredFoodRecognitionProvider();

  @override
  bool get isAvailable => false;

  @override
  Future<AiPredictionResult> analyzeImage({
    required String imagePath,
    required List<String> userAllergens,
  }) async {
    throw const AiModelUnavailableException();
  }
}

/// Persists real AI scan predictions to Supabase (`food_scans`, `scan_ingredients`,
/// `scan_allergen_matches`) and matches allergens against `public.user_allergies`.
class FoodScanRepository {
  FoodScanRepository({
    SupabaseClient? client,
    AllergyRepository? allergyRepository,
    FoodRecognitionProvider? provider,
  })  : _client = client ?? SupabaseConfig.client,
        _allergyRepository = allergyRepository ?? AllergyRepository(client: client),
        _provider = provider ?? const UnconfiguredFoodRecognitionProvider();

  final SupabaseClient _client;
  final AllergyRepository _allergyRepository;
  FoodRecognitionProvider _provider;

  bool get isAiModelConnected => _provider.isAvailable;

  void setProvider(FoodRecognitionProvider provider) {
    _provider = provider;
  }

  /// Runs the registered AI provider (if connected) and stores the real result.
  Future<int> runAndPersistScan({
    required String userId,
    required String imagePath,
  }) async {
    final userAllergies = await _allergyRepository.getUserAllergies(userId);
    final allergyNames = userAllergies.map((a) => a.allergenName).toList();

    final prediction = await _provider.analyzeImage(
      imagePath: imagePath,
      userAllergens: allergyNames,
    );

    return savePredictionResult(userId: userId, prediction: prediction);
  }

  /// Saves a prediction produced by the real AI model into Supabase.
  Future<int> savePredictionResult({
    required String userId,
    required AiPredictionResult prediction,
  }) async {
    final scanRow = await _client
        .from('food_scans')
        .insert({
          'user_id': userId,
          if (prediction.matchedMealId != null)
            'meal_id': prediction.matchedMealId,
          if (prediction.imagePath != null) 'image_path': prediction.imagePath,
          'scanned_food_name': prediction.scannedFoodName,
          if (prediction.matchPercent != null)
            'match_percent': prediction.matchPercent,
          if (prediction.accuracyPercent != null)
            'accuracy_percent': prediction.accuracyPercent,
          if (prediction.portionGrams != null)
            'portion_grams': prediction.portionGrams,
          if (prediction.calories != null) 'calories': prediction.calories,
          if (prediction.proteinG != null) 'protein_g': prediction.proteinG,
          if (prediction.carbsG != null) 'carbs_g': prediction.carbsG,
          if (prediction.fatsG != null) 'fats_g': prediction.fatsG,
          if (prediction.insight != null) 'insight': prediction.insight,
        })
        .select('scan_id')
        .single();

    final scanId = (scanRow['scan_id'] as num).toInt();

    if (prediction.ingredients.isNotEmpty) {
      await _client.from('scan_ingredients').insert(
            prediction.ingredients
                .map((ing) => {
                      'scan_id': scanId,
                      'ingredient_name': ing.name,
                      'is_critical': ing.isCritical,
                    })
                .toList(),
          );
    }

    if (prediction.matchedAllergenIds.isNotEmpty) {
      await _client.from('scan_allergen_matches').upsert(
            prediction.matchedAllergenIds
                .map((allergenId) => {
                      'scan_id': scanId,
                      'allergen_id': allergenId,
                    })
                .toList(),
            onConflict: 'scan_id,allergen_id',
          );
    }

    return scanId;
  }

  /// Fetches the authenticated user's persisted scan history.
  Future<List<Map<String, dynamic>>> getUserScanHistory(String userId) async {
    final rows = await _client
        .from('food_scans')
        .select(
          '*, scan_ingredients(scan_ingredient_id, ingredient_name, is_critical), '
          'scan_allergen_matches(allergen_id, allergens(allergen_name, high_alert))',
        )
        .eq('user_id', userId)
        .order('scanned_at', ascending: false);

    return (rows as List)
        .map((r) => Map<String, dynamic>.from(r as Map))
        .toList();
  }
}
