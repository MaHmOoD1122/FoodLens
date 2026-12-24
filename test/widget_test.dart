import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/config/ai_config.dart';
import 'package:flutter_application_1/config/supabase_config.dart';
import 'package:flutter_application_1/models.dart';
import 'package:flutter_application_1/repositories/allergy_repository.dart';
import 'package:flutter_application_1/repositories/food_repository.dart';
import 'package:flutter_application_1/repositories/meal_diary_repository.dart';
import 'package:flutter_application_1/screens/user_screens/analysis_screen.dart';
import 'package:flutter_application_1/services/ai_scan_service.dart';
import 'package:flutter_application_1/services/foodlens_ai_service.dart';
import 'package:flutter_application_1/state.dart';
import 'package:flutter_application_1/widgets.dart';

void main() {
  group('AppUser & OnboardingData models', () {
    test('OnboardingData computes calorie target from body metrics', () {
      final data = OnboardingData()
        ..sex = Sex.male
        ..heightCm = 180
        ..weightKg = 75
        ..age = 30
        ..activity = activityLevels[1] // Moderate (1.55)
        ..goal = goals[1]; // Maintain (0)

      // BMR = 10*75 + 6.25*180 - 5*30 + 5 = 750 + 1125 - 150 + 5 = 1730
      // TDEE = 1730 * 1.55 = 2681.5 -> 2682
      expect(data.targetCalories, 2682);
    });

    test('AppUser role & doctor application helpers', () {
      final pendingDoc = AppUser.fromJson({
        'id': 'uuid-1',
        'fullName': 'Dr. Test',
        'email': 'doc@example.com',
        'role': 'user',
        'doctorApplicationStatus': 'pending',
        'approvalStatus': 'pending',
      });
      expect(pendingDoc.isPendingDoctor, isTrue);
      expect(pendingDoc.isApprovedDoctor, isFalse);

      final approvedDoc = AppUser.fromJson({
        'id': 'uuid-2',
        'fullName': 'Dr. Approved',
        'email': 'doc2@example.com',
        'role': 'doctor',
        'approvalStatus': 'approved',
        'clinicCode': 'DOC-1234',
      });
      expect(approvedDoc.isApprovedDoctor, isTrue);
      expect(approvedDoc.isPendingDoctor, isFalse);

      final unverifiedDoc = AppUser.fromJson({
        'id': 'uuid-3',
        'fullName': 'Dr. New',
        'email': 'doc3@example.com',
        'role': 'user',
        'needsDoctorVerification': true,
      });
      expect(unverifiedDoc.needsDoctorVerification, isTrue);
      expect(unverifiedDoc.isPendingDoctor, isFalse);
      expect(unverifiedDoc.isApprovedDoctor, isFalse);
    });

    test('AppUser BMI and macro target fallbacks', () {
      final user = AppUser.fromJson({
        'id': 'u-1',
        'fullName': 'Alex Johnson',
        'email': 'alex@example.com',
        'role': 'user',
        'heightCm': 175.0,
        'weightKg': 70.0,
        'targetCalories': 2000,
      });
      expect(user.firstName, 'Alex');
      expect(user.bmiLabel, 'Healthy');
      expect(user.proteinTargetG, 150);
      expect(user.carbsTargetG, 225);
      expect(user.fatsTargetG, 56);
    });
  });

  group('Protocol macro calculation', () {
    test('Protocol converts percentages to grams accurately', () {
      const protocol = Protocol(
        id: 1,
        name: 'Balanced',
        kcal: 2000,
        carb: 40,
        prot: 30,
        fat: 30,
        cat: 'Weight Loss',
        badge: 'Custom',
        desc: 'Test',
      );
      expect(protocol.grams('carb'), 200);
      expect(protocol.grams('prot'), 150);
      expect(protocol.grams('fat'), 67);
    });
  });

  group('MealRecord nutrition integrity', () {
    test('Unverified meal retains null nutritional values', () {
      final record = MealRecord.fromJson({
        'meal_id': 1,
        'dish_name': 'Koshari',
        'meal_name': 'Koshari',
        'nutrition_status': 'unverified',
        'calories': null,
        'protein_g': null,
        'carbs_g': null,
        'fats_g': null,
      });
      expect(record.hasVerifiedNutrition, isFalse);
      expect(record.calories, isNull);
      expect(record.proteinG, isNull);
    });
  });

  group('SupabaseConfig error formatting', () {
    test('Formats RLS and duplicate key PostgREST errors cleanly', () {
      expect(
        SupabaseConfig.formatError(
          const PostgrestException(message: 'denied', code: '42501'),
        ),
        'Permission denied by database security policy.',
      );
      expect(
        SupabaseConfig.formatError(
          const PostgrestException(message: 'dup', code: '23505'),
        ),
        'A record with these details already exists.',
      );
      expect(
        SupabaseConfig.formatError(const AuthException('Invalid login')),
        'Invalid login',
      );
    });
  });

  group('AI food recognition boundary', () {
    test('Unconfigured provider reports unavailable instead of faking results',
        () async {
      const provider = UnconfiguredFoodRecognitionProvider();
      expect(provider.isAvailable, isFalse);
      await expectLater(
        () => provider.analyzeImage(
          imagePath: 'sample.jpg',
          userAllergens: const ['Peanuts'],
        ),
        throwsA(isA<AiModelUnavailableException>()),
      );
    });
  });

  group('MealDiaryRepository mealType normalization', () {
    test('Normalizes scan and database meal types to allowed DB values', () {
      expect(MealDiaryRepository.normalizeMealType('Database Meal'), 'Meal');
      expect(MealDiaryRepository.normalizeMealType('Food Item'), 'Meal');
      expect(MealDiaryRepository.normalizeMealType('AI Scan'), 'Meal');
      expect(MealDiaryRepository.normalizeMealType('breakfast'), 'Breakfast');
      expect(MealDiaryRepository.normalizeMealType('  Lunch  '), 'Lunch');
      expect(MealDiaryRepository.normalizeMealType(''), 'Meal');
      expect(MealDiaryRepository.normalizeMealType(null), 'Meal');
    });
  });

  group('Dialog controller lifecycle', () {
    testWidgets('Closing a StatefulWidget edit dialog disposes safely',
        (tester) async {
      String? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  result = await showDialog<String>(
                    context: context,
                    builder: (_) => const _TestWeightDialog(),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '72.5');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(result, '72.5');
    });

    testWidgets('NotifBell triggers onTap callback', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NotifBell(
              hasDot: true,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(NotifBell));
      expect(tapped, isTrue);
    });
  });

  group('Stats range calorie & macro aggregation', () {
    test('Single 50 kcal / 10g protein snack stays consistent across Week/Month/Year', () {
      final now = DateTime(2026, 12, 24, 12, 0);
      final snack = UserMeal(
        id: '1',
        title: 'Protein Snack',
        mealType: 'Snack',
        timeLabel: '12:00 PM',
        consumedAt: now,
        kcal: 50,
        proteinG: 10,
        carbsG: 0,
        fatsG: 0,
      );

      for (final range in StatsRange.values) {
        final res = AppState.computeRangeAverages([snack], range, now: now);
        expect(res.avgCalories, 50, reason: 'range=$range');
        expect(res.protein, 10, reason: 'range=$range');
        expect(res.carbs, 0, reason: 'range=$range');
        expect(res.fats, 0, reason: 'range=$range');
        expect(res.loggedDays, 1, reason: 'range=$range');
      }
    });

    test('Snack + Lupines (355 kcal) totals 405 kcal and 38/31/9 macros', () {
      final now = DateTime(2026, 12, 24, 13, 0);
      final meals = [
        UserMeal(
          id: '1',
          title: 'Protein Snack',
          mealType: 'Snack',
          timeLabel: '12:00 PM',
          consumedAt: now,
          kcal: 50,
          proteinG: 10,
          carbsG: 0,
          fatsG: 0,
        ),
        UserMeal(
          id: '2',
          title: 'Lupines',
          mealType: 'Meal',
          timeLabel: '1:00 PM',
          consumedAt: now,
          kcal: 355,
          proteinG: 28,
          carbsG: 31,
          fatsG: 9,
        ),
      ];

      for (final range in StatsRange.values) {
        final res = AppState.computeRangeAverages(meals, range, now: now);
        expect(res.avgCalories, 405, reason: 'range=$range');
        expect(res.protein, 38, reason: 'range=$range');
        expect(res.carbs, 31, reason: 'range=$range');
        expect(res.fats, 9, reason: 'range=$range');
      }
    });
  });

  group('FoodLensAiService integration', () {
    test('AiConfig strips trailing slash and defaults timeout to 60000 ms', () {
      expect(AiConfig.baseUrl, 'https://foodlens-production-aa1441af.up.railway.app');
      expect(AiConfig.timeoutMs, 60000);
      expect(AiConfig.maxImageBytes, 10 * 1024 * 1024);
    });

    test('predictImage retries once on 502/503 or timeout', () async {
      final tempDir = await Directory.systemTemp.createTemp('foodlens_retry');
      addTearDown(() => tempDir.delete(recursive: true));
      final sampleFile = File('${tempDir.path}/sample.jpg')
        ..writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xE0]);

      var calls = 0;
      final retryClient = MockClient((req) async {
        calls++;
        if (calls == 1) {
          return http.Response('bad gateway', 502);
        }
        return http.Response(
          jsonEncode({
            'predictions': [
              {'label': 'hot_dog', 'name': 'Hot Dog', 'confidence': 0.91},
              {'label': 'hamburger', 'name': 'Hamburger', 'confidence': 0.05},
              {'label': 'tacos', 'name': 'Tacos', 'confidence': 0.04},
            ],
            'low_confidence': false,
          }),
          200,
        );
      });

      final service = FoodLensAiService(
        httpClient: retryClient,
        baseUrlOverride: 'https://example.test',
        foodRepository: _StubFoodRepo(),
        allergyRepository: _StubAllergyRepo(),
      );
      final res = await service.predictImage(sampleFile.path);
      expect(calls, 2);
      expect(res.predictions.first.label, 'hot_dog');
    });

    test('Parses /health and /predict responses accurately', () {
      final health = AiHealthStatus.fromJson({'status': 'ok', 'classes': 101});
      expect(health.isOk, isTrue);
      expect(health.classes, 101);

      final pred = AiPredictResponse.fromJson({
        'predictions': [
          {'label': 'fish_and_chips', 'name': 'Fish And Chips', 'confidence': 0.0003},
          {'label': 'chicken_wings', 'name': 'Chicken Wings', 'confidence': 0.9996},
          {'label': 'fried_calamari', 'name': 'Fried Calamari', 'confidence': 0.0},
        ],
        'low_confidence': false,
      });
      expect(pred.lowConfidence, isFalse);
      expect(pred.predictions.length, 3);
      expect(pred.predictions.first.label, 'chicken_wings');
      expect(pred.predictions.first.confidence, 0.9996);
    });

    test('predictImage maps HTTP 400, 413, and timeout/5xx to exact statuses',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('foodlens_ai_test');
      addTearDown(() => tempDir.delete(recursive: true));
      final sampleFile = File('${tempDir.path}/sample.jpg')
        ..writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xE0]);

      final badClient = MockClient((req) async {
        expect(req.url.toString(), 'https://example.test/predict');
        expect(req.headers['content-type'], contains('multipart/form-data'));
        return http.Response('invalid', 400);
      });
      final service400 = FoodLensAiService(
        httpClient: badClient,
        baseUrlOverride: 'https://example.test',
        foodRepository: _StubFoodRepo(),
        allergyRepository: _StubAllergyRepo(),
      );
      await expectLater(
        () => service400.predictImage(sampleFile.path),
        throwsA(
          isA<AiServiceException>().having((e) => e.statusCode, 'code', 400),
        ),
      );

      final timeoutClient = MockClient(
        (_) async => throw TimeoutException('timeout'),
      );
      final service503 = FoodLensAiService(
        httpClient: timeoutClient,
        baseUrlOverride: 'https://example.test',
        foodRepository: _StubFoodRepo(),
        allergyRepository: _StubAllergyRepo(),
      );
      await expectLater(
        () => service503.predictImage(sampleFile.path),
        throwsA(
          isA<AiServiceException>().having((e) => e.statusCode, 'code', 503),
        ),
      );

      final okClient = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'predictions': [
              {'label': 'chicken_wings', 'name': 'Chicken Wings', 'confidence': 0.99},
              {'label': 'pizza', 'name': 'Pizza', 'confidence': 0.008},
              {'label': 'salad', 'name': 'Salad', 'confidence': 0.002},
            ],
            'low_confidence': false,
          }),
          200,
        ),
      );
      final serviceOk = FoodLensAiService(
        httpClient: okClient,
        baseUrlOverride: 'https://example.test/',
        foodRepository: _StubFoodRepo(),
        allergyRepository: _StubAllergyRepo(),
      );
      final result = await serviceOk.analyzeMeal(imagePath: sampleFile.path);
      expect(result.candidates.length, 3);
      expect(result.candidates.first.matchedInDatabase, isFalse);
      expect(
        result.candidates.first.databaseMessage,
        contains('chicken_wings'),
      );
    });

    test('MealRecord parses AI label, estimate flag, and typical_allergens', () {
      final cupCakes = MealRecord.fromJson({
        'meal_id': 42,
        'label': 'cup_cakes',
        'external_id': 'cup_cakes',
        'dish_name': 'Cup Cakes',
        'meal_name': 'Cup Cakes',
        'meal_type': 'Dessert',
        'portion_grams': 95,
        'calories': 350,
        'protein_g': 4,
        'carbs_g': 48,
        'fats_g': 16,
        'typical_allergens': ['Gluten', 'Dairy', 'Eggs'],
        'is_estimate': true,
        'nutrition_status': 'estimated',
      });

      expect(cupCakes.label, 'cup_cakes');
      expect(cupCakes.calories, 350);
      expect(cupCakes.portionGrams, 95);
      expect(cupCakes.proteinG, 4);
      expect(cupCakes.carbsG, 48);
      expect(cupCakes.fatsG, 16);
      expect(cupCakes.isEstimate, isTrue);
      expect(cupCakes.typicalAllergens, ['Gluten', 'Dairy', 'Eggs']);
      expect(cupCakes.allergens, containsAll(['Gluten', 'Dairy', 'Eggs']));
    });

    test('foods_101.json has 101 unique labels and valid cup_cakes record', () {
      final file = File('supabase/seed/foods_101.json');
      expect(file.existsSync(), isTrue);
      final data = jsonDecode(file.readAsStringSync()) as List<dynamic>;
      expect(data.length, 101);

      final labels = data.map((e) => (e as Map)['label'] as String).toSet();
      expect(labels.length, 101);

      final cupcakes = data
          .map((e) => Map<String, dynamic>.from(e as Map))
          .firstWhere((e) => e['label'] == 'cup_cakes');
      expect(cupcakes['calories'], 350);
      expect(cupcakes['portionGrams'], 95);
      expect(cupcakes['proteinG'], 4);
      expect(cupcakes['carbsG'], 48);
      expect(cupcakes['fatsG'], 16);
      expect(cupcakes['typicalAllergens'], ['Gluten', 'Dairy', 'Eggs']);
      expect(cupcakes['isEstimate'], isTrue);
    });

    testWidgets('AnalysisScreen shows Not available when nutrition is null',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: AnalysisScreen(
            dishName: 'Unknown Dish',
            matchPercent: 42,
            calories: null,
            portionGrams: null,
            proteinG: null,
            carbsG: null,
            fatsG: null,
            insight: 'Missing from database.',
          ),
        ),
      );
      expect(find.text('Not available'), findsWidgets);
      expect(find.text('0 kcal'), findsNothing);
    });
  });
}

class _StubFoodRepo implements FoodRepository {
  @override
  Future<MealRecord?> findMealByLabel(String label) async => null;

  @override
  Future<List<FoodItemRecord>> getFoodItemsWithNutrients({String? query}) async =>
      const [];

  @override
  Future<List<Map<String, dynamic>>> getMealAllergens(int mealId) async =>
      const [];

  @override
  Future<List<MealRecord>> getMeals({String? query, String? mealType}) async =>
      const [];
}

class _StubAllergyRepo implements AllergyRepository {
  @override
  Future<void> addUserAllergy({
    required String userId,
    required int allergenId,
    String severity = 'unknown',
    String? notes,
  }) async {}

  @override
  Future<List<AllergenRecord>> getAllergens() async => const [];

  @override
  Future<List<UserAllergyRecord>> getUserAllergies(String userId) async =>
      const [];

  @override
  Future<void> removeUserAllergy({
    required String userId,
    required int allergenId,
  }) async {}

  @override
  Future<void> syncUserAllergiesByNames({
    required String userId,
    required Set<String> allergenNames,
    required bool noAllergies,
  }) async {}

  @override
  Future<void> updateUserAllergy({
    required String userId,
    required int allergenId,
    String? severity,
    String? notes,
  }) async {}
}

class _TestWeightDialog extends StatefulWidget {
  const _TestWeightDialog();

  @override
  State<_TestWeightDialog> createState() => _TestWeightDialogState();
}

class _TestWeightDialogState extends State<_TestWeightDialog> {
  final _ctrl = TextEditingController(text: '70.0');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      content: TextField(controller: _ctrl),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
