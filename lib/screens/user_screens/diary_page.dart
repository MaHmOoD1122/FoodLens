import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../state.dart';
import '../../theme.dart';
import '../../widgets.dart';

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key});

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  int _range = 0; // 0 = Week, 1 = Month

  static const List<UserMeal> _yesterdayMockMeals = [
    UserMeal(
      id: 'y-1',
      title: 'Margherita pizza',
      mealType: 'Dinner',
      timeLabel: '7:30 PM · 260g',
      grams: 260,
      kcal: 690,
      proteinG: 28,
      carbsG: 78,
      fatsG: 26,
    ),
    UserMeal(
      id: 'y-2',
      title: 'Chicken rice bowl',
      mealType: 'Lunch',
      timeLabel: '1:00 PM · 400g',
      grams: 400,
      kcal: 560,
      proteinG: 42,
      carbsG: 62,
      fatsG: 14,
    ),
  ];

  @override
  void initState() {
    super.initState();
    // TODO(backend): Replace mock seeding with GET /api/v1/diary
    app.seedMockMealsForCurrentUser();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final meals = app.currentUserMeals;
        final totalToday = app.totalConsumedToday;
        final isMonth = _range == 1;
        final chartValues = app.diarySeries(isMonth: isMonth);
        final avgKcal = app.diaryDailyAverage.round();
        final yesterdayMeals = app.useMockData
            ? _yesterdayMockMeals
            : const <UserMeal>[];
        final yesterdayTotal = yesterdayMeals.fold<int>(
          0,
          (sum, m) => sum + m.kcal,
        );

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Diary', style: ts(22, w: FontWeight.w800)),
                  SegToggle(
                    items: const ['Week', 'Month'],
                    index: _range,
                    onChanged: (i) => setState(() => _range = i),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Daily average', style: ts(11, color: C.sub)),
                        Pill(app.diaryDeltaLabel, bg: C.greenTint, fg: C.green),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('$avgKcal', style: ts(26, w: FontWeight.w800)),
                        const SizedBox(width: 4),
                        Text('kcal', style: ts(12, color: C.sub)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    WeekBarChart(values: chartValues, height: 160),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SectionHeader(
                'Today',
                trailing: Text('$totalToday kcal', style: ts(11, color: C.sub)),
              ),
              const SizedBox(height: 10),
              if (meals.isEmpty)
                AppCard(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'No scans or meals logged for this account yet.',
                        style: ts(12.5, color: C.sub),
                      ),
                    ),
                  ),
                )
              else
                for (final m in meals) ...[
                  MealTile(
                    icon: LucideIcons.utensils,
                    color: m.hasAllergyWarning ? C.red : C.green,
                    tint: m.hasAllergyWarning ? C.redTint : C.greenTint,
                    title: m.title,
                    subtitle: '${m.mealType} · ${m.timeLabel}',
                    kcal: m.kcal,
                  ),
                  const SizedBox(height: 10),
                ],
              if (yesterdayMeals.isNotEmpty) ...[
                const SizedBox(height: 8),
                SectionHeader(
                  'Yesterday',
                  trailing: Text(
                    '$yesterdayTotal kcal',
                    style: ts(11, color: C.sub),
                  ),
                ),
                const SizedBox(height: 10),
                for (final m in yesterdayMeals) ...[
                  MealTile(
                    icon: LucideIcons.utensils,
                    color: m.hasAllergyWarning ? C.red : C.green,
                    tint: m.hasAllergyWarning ? C.redTint : C.greenTint,
                    title: m.title,
                    subtitle: '${m.mealType} · ${m.timeLabel}',
                    kcal: m.kcal,
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}
