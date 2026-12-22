import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../load_widgets.dart';
import '../../services/api_service.dart';
import '../../services/local_auth_service.dart';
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

  Future<void> _confirmDelete(UserMeal meal) async {
    final delete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete meal?'),
        content: Text('${meal.title} will be removed from your diary.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('Delete', style: ts(14, color: C.red)),
          ),
        ],
      ),
    );
    if (delete != true) return;
    try {
      await app.deleteMeal(meal.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(apiErrorText(e))));
    }
  }

  Widget _mealTile(UserMeal m) => GestureDetector(
    onLongPress: () => _confirmDelete(m),
    child: MealTile(
      icon: LucideIcons.utensils,
      color: m.hasAllergyWarning ? C.red : C.green,
      tint: m.hasAllergyWarning ? C.redTint : C.greenTint,
      title: m.title,
      subtitle: '${m.mealType} · ${m.timeLabel}',
      kcal: m.kcal,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final meals = app.currentUserMeals;
        final totalToday = app.totalConsumedToday;
        final isMonth = _range == 1;
        final summary = app.summary(
          isMonth ? StatsRange.month : StatsRange.week,
        );
        final target =
            LocalAuthService.instance.currentUser?.targetCalories ?? 2000;
        final now = DateTime.now();
        final yesterdayMeals = app.mealsOn(
          DateTime(now.year, now.month, now.day - 1),
        );
        final yesterdayTotal = yesterdayMeals.fold<int>(
          0,
          (sum, m) => sum + m.kcal,
        );

        return SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: app.refreshUserData,
            child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              if (app.mealsError != null)
                ErrorBanner(message: app.mealsError!, onRetry: app.loadMeals),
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
                        Pill(
                          summary.changeLabel(isMonth ? 'month' : 'week'),
                          bg: C.greenTint,
                          fg: C.green,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('${summary.avgKcal}', style: ts(26, w: FontWeight.w800)),
                        const SizedBox(width: 4),
                        Text('kcal', style: ts(12, color: C.sub)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    WeekBarChart(
                      values: summary.values,
                      labels: summary.labels,
                      goal: target.toDouble(),
                      height: 160,
                    ),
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
                        app.mealsLoading
                            ? 'Loading meals...'
                            : 'No meals logged today yet.',
                        style: ts(12.5, color: C.sub),
                      ),
                    ),
                  ),
                )
              else
                for (final m in meals) ...[
                  _mealTile(m),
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
                  _mealTile(m),
                  const SizedBox(height: 10),
                ],
              ],
            ],
            ),
          ),
        );
      },
    );
  }
}
