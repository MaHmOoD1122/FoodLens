import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

class MealRecord {
  final int mealId;
  final String? label;
  final String? externalId;
  final String dishName;
  final String mealName;
  final String? mealType;
  final String? imagePath;
  final double? portionGrams;
  final double? calories;
  final double? proteinG;
  final double? carbsG;
  final double? fatsG;
  final String nutritionStatus;
  final String? nutritionSourceNote;
  final bool ingredientsConfirmed;
  final bool isEstimate;
  final List<String> typicalAllergens;
  final String? insight;
  final List<String> ingredients;
  final List<String> allergens;

  const MealRecord({
    required this.mealId,
    this.label,
    this.externalId,
    required this.dishName,
    required this.mealName,
    this.mealType,
    this.imagePath,
    this.portionGrams,
    this.calories,
    this.proteinG,
    this.carbsG,
    this.fatsG,
    this.nutritionStatus = 'unverified',
    this.nutritionSourceNote,
    this.ingredientsConfirmed = false,
    this.isEstimate = false,
    this.typicalAllergens = const [],
    this.insight,
    this.ingredients = const [],
    this.allergens = const [],
  });

  bool get hasVerifiedNutrition => calories != null;

  factory MealRecord.fromJson(Map<String, dynamic> json) {
    final ingredientNames = <String>[];
    final allergenNames = <String>{};
    final rawTypical = json['typical_allergens'];
    final typical = <String>[];
    if (rawTypical is List) {
      for (final a in rawTypical) {
        final name = a?.toString().trim() ?? '';
        if (name.isNotEmpty) {
          typical.add(name);
          allergenNames.add(name);
        }
      }
    }

    final rawMealIngs = json['meal_ingredients'];
    if (rawMealIngs is List) {
      for (final entry in rawMealIngs) {
        if (entry is! Map) continue;
        final ing = entry['ingredients'];
        if (ing is! Map) continue;
        final ingName = (ing['ingredient_name'] as String?)?.trim();
        if (ingName != null && ingName.isNotEmpty) {
          final qtyText = (entry['quantity_text'] as String?)?.trim();
          ingredientNames.add(
            qtyText != null && qtyText.isNotEmpty ? '$ingName ($qtyText)' : ingName,
          );
        }
        final rawIngAllergens = ing['ingredient_allergens'];
        if (rawIngAllergens is List) {
          for (final ia in rawIngAllergens) {
            if (ia is! Map) continue;
            final a = ia['allergens'];
            final aName = (a is Map ? a['allergen_name'] : null) as String?;
            if (aName != null && aName.trim().isNotEmpty) {
              allergenNames.add(aName.trim());
            }
          }
        }
      }
    }

    final status = (json['nutrition_status'] as String?) ?? 'unverified';
    return MealRecord(
      mealId: (json['meal_id'] as num).toInt(),
      label: json['label'] as String?,
      externalId: json['external_id'] as String?,
      dishName: (json['dish_name'] as String?) ?? '',
      mealName: (json['meal_name'] as String?) ?? '',
      mealType: json['meal_type'] as String?,
      imagePath: json['image_path'] as String?,
      portionGrams: (json['portion_grams'] as num?)?.toDouble(),
      calories: (json['calories'] as num?)?.toDouble(),
      proteinG: (json['protein_g'] as num?)?.toDouble(),
      carbsG: (json['carbs_g'] as num?)?.toDouble(),
      fatsG: (json['fats_g'] as num?)?.toDouble(),
      nutritionStatus: status,
      nutritionSourceNote: json['nutrition_source_note'] as String?,
      ingredientsConfirmed: (json['ingredients_confirmed'] as bool?) ?? false,
      isEstimate: (json['is_estimate'] as bool?) ?? status == 'estimated',
      typicalAllergens: typical,
      insight: json['insight'] as String?,
      ingredients: ingredientNames,
      allergens: allergenNames.toList(),
    );
  }
}

class FoodNutrientRecord {
  final int foodId;
  final String nutrientCode;
  final String nutrientName;
  final double amount;
  final String unit;
  final double basisGrams;

  const FoodNutrientRecord({
    required this.foodId,
    required this.nutrientCode,
    required this.nutrientName,
    required this.amount,
    required this.unit,
    this.basisGrams = 100.0,
  });

  factory FoodNutrientRecord.fromJson(Map<String, dynamic> json) {
    return FoodNutrientRecord(
      foodId: (json['food_id'] as num).toInt(),
      nutrientCode: (json['nutrient_code'] as String?) ?? '',
      nutrientName: (json['nutrient_name'] as String?) ?? '',
      amount: (json['amount'] as num).toDouble(),
      unit: (json['unit'] as String?) ?? '',
      basisGrams: (json['basis_grams'] as num?)?.toDouble() ?? 100.0,
    );
  }
}

class FoodItemRecord {
  final int foodId;
  final String foodName;
  final String? foodNameAr;
  final String dataType;
  final String ediblePortionBasis;
  final int sourceId;
  final String? sourceFoodCode;
  final List<FoodNutrientRecord> nutrients;

  const FoodItemRecord({
    required this.foodId,
    required this.foodName,
    this.foodNameAr,
    this.dataType = 'food_composition_table',
    this.ediblePortionBasis = '100 g edible portion',
    required this.sourceId,
    this.sourceFoodCode,
    this.nutrients = const [],
  });

  double? _findNutrient(bool Function(FoodNutrientRecord n) test) {
    for (final n in nutrients) {
      if (test(n)) return n.amount;
    }
    return null;
  }

  /// Energy in kcal from database nutrients if present (never fabricated).
  double? get caloriesKcal => _findNutrient((n) {
        final code = n.nutrientCode.toUpperCase();
        final name = n.nutrientName.toLowerCase();
        final unit = n.unit.toLowerCase();
        return (code.contains('ENER') || name.contains('energy') || name.contains('calorie')) &&
            unit.contains('kcal');
      });

  double? get proteinG => _findNutrient((n) {
        final code = n.nutrientCode.toUpperCase();
        final name = n.nutrientName.toLowerCase();
        return code.contains('PROT') || name.contains('protein');
      });

  double? get carbsG => _findNutrient((n) {
        final code = n.nutrientCode.toUpperCase();
        final name = n.nutrientName.toLowerCase();
        return code.contains('CHOCDF') || name.contains('carbohydrate') || name.contains('carb');
      });

  double? get fatsG => _findNutrient((n) {
        final code = n.nutrientCode.toUpperCase();
        final name = n.nutrientName.toLowerCase();
        return code == 'FAT' || code.contains('LIPID') || name.contains('total fat') || name == 'fat';
      });

  factory FoodItemRecord.fromJson(Map<String, dynamic> json) {
    final foodId = (json['food_id'] as num).toInt();
    final rawNutrients = json['food_nutrients'];
    final nutrients = <FoodNutrientRecord>[];
    if (rawNutrients is List) {
      for (final n in rawNutrients) {
        if (n is Map) {
          nutrients.add(
            FoodNutrientRecord.fromJson({
              ...Map<String, dynamic>.from(n),
              'food_id': foodId,
            }),
          );
        }
      }
    }
    return FoodItemRecord(
      foodId: foodId,
      foodName: (json['food_name'] as String?) ?? '',
      foodNameAr: json['food_name_ar'] as String?,
      dataType: (json['data_type'] as String?) ?? 'food_composition_table',
      ediblePortionBasis:
          (json['edible_portion_basis'] as String?) ?? '100 g edible portion',
      sourceId: (json['source_id'] as num?)?.toInt() ?? 0,
      sourceFoodCode: json['source_food_code'] as String?,
      nutrients: nutrients,
    );
  }
}

class FoodRepository {
  FoodRepository({SupabaseClient? client})
      : _client = client ?? SupabaseConfig.client;

  final SupabaseClient _client;

  /// Looks up a food strictly by the exact AI `label` (e.g. `"cup_cakes"`),
  /// NEVER by display name. Falls back to `external_id` only if the `label`
  /// column migration has not been executed on the database yet.
  Future<MealRecord?> findMealByLabel(String label) async {
    final cleanLabel = label.trim();
    if (cleanLabel.isEmpty) return null;

    const fullColumns =
        'meal_id, label, external_id, dish_name, meal_name, meal_type, image_path, '
        'portion_grams, calories, protein_g, carbs_g, fats_g, '
        'typical_allergens, is_estimate, '
        'nutrition_status, nutrition_source_note, ingredients_confirmed, insight, '
        'meal_ingredients(quantity_text, ingredients(ingredient_name, '
        'ingredient_allergens(allergens(allergen_name))))';

    const legacyColumns =
        'meal_id, external_id, dish_name, meal_name, meal_type, image_path, '
        'portion_grams, calories, protein_g, carbs_g, fats_g, '
        'nutrition_status, nutrition_source_note, ingredients_confirmed, insight, '
        'meal_ingredients(quantity_text, ingredients(ingredient_name, '
        'ingredient_allergens(allergens(allergen_name))))';

    try {
      final byLabel = await _client
          .from('meals')
          .select(fullColumns)
          .eq('label', cleanLabel)
          .maybeSingle();
      if (byLabel != null) {
        return MealRecord.fromJson(Map<String, dynamic>.from(byLabel));
      }
      return null;
    } on PostgrestException catch (e) {
      if (e.code != '42703' && e.code != 'PGRST204') rethrow;
      final byExternalId = await _client
          .from('meals')
          .select(legacyColumns)
          .eq('external_id', cleanLabel)
          .maybeSingle();
      if (byExternalId != null) {
        return MealRecord.fromJson(Map<String, dynamic>.from(byExternalId));
      }
      return null;
    }
  }

  Future<List<MealRecord>> getMeals({String? query, String? mealType}) async {
    const fullColumns =
        'meal_id, label, external_id, dish_name, meal_name, meal_type, image_path, '
        'portion_grams, calories, protein_g, carbs_g, fats_g, '
        'typical_allergens, is_estimate, '
        'nutrition_status, nutrition_source_note, ingredients_confirmed, insight, '
        'meal_ingredients(quantity_text, ingredients(ingredient_name, '
        'ingredient_allergens(allergens(allergen_name))))';

    const legacyColumns =
        'meal_id, external_id, dish_name, meal_name, meal_type, image_path, '
        'portion_grams, calories, protein_g, carbs_g, fats_g, '
        'nutrition_status, nutrition_source_note, ingredients_confirmed, insight, '
        'meal_ingredients(quantity_text, ingredients(ingredient_name, '
        'ingredient_allergens(allergens(allergen_name))))';

    Future<List<MealRecord>> runQuery(String columns) async {
      var request = _client.from('meals').select(columns);

      final trimmed = query?.trim() ?? '';
      if (trimmed.isNotEmpty) {
        request = request.or(
          'meal_name.ilike.%$trimmed%,dish_name.ilike.%$trimmed%',
        );
      }
      if (mealType != null && mealType.trim().isNotEmpty) {
        request = request.ilike('meal_type', '%${mealType.trim()}%');
      }

      final rows = await request.order('meal_name', ascending: true);
      return (rows as List)
          .map((r) => MealRecord.fromJson(Map<String, dynamic>.from(r as Map)))
          .toList();
    }

    try {
      return await runQuery(fullColumns);
    } on PostgrestException catch (e) {
      if (e.code != '42703' && e.code != 'PGRST204') rethrow;
      return await runQuery(legacyColumns);
    }
  }

  Future<List<FoodItemRecord>> getFoodItemsWithNutrients({String? query}) async {
    var request = _client.from('food_items').select(
          'food_id, food_name, food_name_ar, data_type, edible_portion_basis, '
          'source_id, source_food_code, '
          'food_nutrients(nutrient_code, nutrient_name, amount, unit, basis_grams)',
        );

    final trimmed = query?.trim() ?? '';
    if (trimmed.isNotEmpty) {
      request = request.or(
        'food_name.ilike.%$trimmed%,food_name_ar.ilike.%$trimmed%',
      );
    }

    final rows = await request.order('food_name', ascending: true);
    return (rows as List)
        .map(
          (r) => FoodItemRecord.fromJson(Map<String, dynamic>.from(r as Map)),
        )
        .toList();
  }

  Future<List<Map<String, dynamic>>> getMealAllergens(int mealId) async {
    final rows = await _client
        .from('meal_ingredients')
        .select(
          'quantity_text, quantity_g, '
          'ingredients(ingredient_id, ingredient_name, '
          'ingredient_allergens(allergens(allergen_id, allergen_name, high_alert, note)))',
        )
        .eq('meal_id', mealId);

    return (rows as List)
        .map((r) => Map<String, dynamic>.from(r as Map))
        .toList();
  }
}
