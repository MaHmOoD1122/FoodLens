import 'repositories/allergy_repository.dart';
import 'repositories/food_repository.dart';
import 'repositories/meal_diary_repository.dart';

/// Compatibility wrapper delegating to the real Supabase repositories.
/// Prefer using [FoodRepository], [AllergyRepository], and [MealDiaryRepository] directly.
class FoodLensApi {
  FoodLensApi({
    FoodRepository? foodRepository,
    AllergyRepository? allergyRepository,
    MealDiaryRepository? diaryRepository,
  })  : _foodRepository = foodRepository ?? FoodRepository(),
        _allergyRepository = allergyRepository ?? AllergyRepository(),
        _diaryRepository = diaryRepository ?? MealDiaryRepository();

  final FoodRepository _foodRepository;
  final AllergyRepository _allergyRepository;
  final MealDiaryRepository _diaryRepository;

  Future<List<MealRecord>> getMeals({String? query, String? mealType}) =>
      _foodRepository.getMeals(query: query, mealType: mealType);

  Future<List<AllergenRecord>> getAllergens() =>
      _allergyRepository.getAllergens();

  Future<List<FoodItemRecord>> getFoodsWithNutrients({String? query}) =>
      _foodRepository.getFoodItemsWithNutrients(query: query);

  /// Note: `userId` is a Supabase Auth UUID string (`public.meal_diary.user_id`).
  Future<MealDiaryRecord> addDiaryEntry({
    required String userId,
    required String title,
    required String mealType,
    double? calories,
    double? portionGrams,
    double? proteinG,
    double? carbsG,
    double? fatsG,
    bool allergyWarning = false,
    int? mealId,
  }) =>
      _diaryRepository.createEntry(
        userId: userId,
        title: title,
        mealType: mealType,
        calories: calories,
        portionGrams: portionGrams,
        proteinG: proteinG,
        carbsG: carbsG,
        fatsG: fatsG,
        allergyWarning: allergyWarning,
        mealId: mealId,
      );
}
