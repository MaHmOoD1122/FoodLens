import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/config/supabase_config.dart';
import 'package:flutter_application_1/models.dart';
import 'package:flutter_application_1/repositories/food_repository.dart';
import 'package:flutter_application_1/services/ai_scan_service.dart';
import 'package:flutter_application_1/state.dart';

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
}
