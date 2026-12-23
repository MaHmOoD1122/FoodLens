import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../config/supabase_config.dart';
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

  @override
  void initState() {
    super.initState();
    app.loadCurrentUserMeals();
  }

  Future<void> _showEntryDialog({UserMeal? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final kcalCtrl = TextEditingController(
      text: existing?.kcal?.toString() ?? '',
    );
    final gramsCtrl = TextEditingController(
      text: existing?.grams?.toString() ?? '',
    );
    String mealType = existing?.mealType ?? 'Meal';
    if (!['Breakfast', 'Lunch', 'Dinner', 'Snack', 'Meal'].contains(mealType)) {
      mealType = 'Meal';
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text(existing == null ? 'Add meal entry' : 'Edit meal entry'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Meal name'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: mealType,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: const [
                    DropdownMenuItem(value: 'Breakfast', child: Text('Breakfast')),
                    DropdownMenuItem(value: 'Lunch', child: Text('Lunch')),
                    DropdownMenuItem(value: 'Dinner', child: Text('Dinner')),
                    DropdownMenuItem(value: 'Snack', child: Text('Snack')),
                    DropdownMenuItem(value: 'Meal', child: Text('Meal')),
                  ],
                  onChanged: (v) => setDialog(() => mealType = v ?? 'Meal'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: kcalCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Calories (optional)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: gramsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Portion in grams (optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (existing?.diaryId != null)
              TextButton(
                onPressed: () async {
                  Navigator.pop(ctx, false);
                  try {
                    await app.deleteMealForCurrentUser(existing!.diaryId!);
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Meal entry deleted.')),
                    );
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(SupabaseConfig.formatError(e)),
                        backgroundColor: C.red,
                      ),
                    );
                  }
                },
                child: const Text('Delete', style: TextStyle(color: C.red)),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final title = titleCtrl.text.trim();
    final kcal = int.tryParse(kcalCtrl.text.trim());
    final grams = int.tryParse(gramsCtrl.text.trim());
    titleCtrl.dispose();
    kcalCtrl.dispose();
    gramsCtrl.dispose();

    if (saved != true || title.isEmpty || !mounted) return;

    try {
      if (existing?.diaryId != null) {
        await app.updateMealForCurrentUser(
          diaryId: existing!.diaryId!,
          title: title,
          mealType: mealType,
          kcal: kcal,
          grams: grams,
        );
      } else {
        await app.logMealForCurrentUser(
          title: title,
          mealType: mealType,
          kcal: kcal,
          grams: grams,
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(SupabaseConfig.formatError(e)),
          backgroundColor: C.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final meals = app.currentUserMeals;
        final yesterdayMeals = app.yesterdayUserMeals;
        final totalToday = app.totalConsumedToday;
        final yesterdayTotal =
            yesterdayMeals.fold<int>(0, (sum, m) => sum + (m.kcal ?? 0));
        final isMonth = _range == 1;
        final chartValues = app.diarySeries(isMonth: isMonth);
        final avgKcal = app.diaryDailyAverage(isMonth: isMonth).round();
        final goalKcal =
            (LocalAuthService.instance.currentUser?.targetCalories ?? 2000)
                .toDouble();

        return SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: app.loadCurrentUserMeals,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Text('Diary', style: ts(22, w: FontWeight.w800)),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () => _showEntryDialog(),
                          icon: const Icon(LucideIcons.plusCircle, color: C.green),
                          tooltip: 'Add meal entry',
                        ),
                      ],
                    ),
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
                            app.diaryDeltaLabel(isMonth: isMonth),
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
                          Text('$avgKcal', style: ts(26, w: FontWeight.w800)),
                          const SizedBox(width: 4),
                          Text('kcal', style: ts(12, color: C.sub)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      WeekBarChart(
                        values: chartValues,
                        goal: goalKcal,
                        selected: chartValues.isEmpty ? 0 : chartValues.length - 1,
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
                if (app.isLoadingMeals && meals.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (app.mealsError != null && meals.isEmpty)
                  AppCard(
                    child: Text(
                      'Could not load diary: ${app.mealsError}',
                      style: ts(12.5, color: C.red),
                    ),
                  )
                else if (meals.isEmpty)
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
                    GestureDetector(
                      onTap: () => _showEntryDialog(existing: m),
                      child: MealTile(
                        icon: LucideIcons.utensils,
                        color: m.hasAllergyWarning ? C.red : C.green,
                        tint: m.hasAllergyWarning ? C.redTint : C.greenTint,
                        title: m.title,
                        subtitle: '${m.mealType} · ${m.timeLabel}',
                        kcal: m.kcal,
                      ),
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
                    GestureDetector(
                      onTap: () => _showEntryDialog(existing: m),
                      child: MealTile(
                        icon: LucideIcons.utensils,
                        color: m.hasAllergyWarning ? C.red : C.green,
                        tint: m.hasAllergyWarning ? C.redTint : C.greenTint,
                        title: m.title,
                        subtitle: '${m.mealType} · ${m.timeLabel}',
                        kcal: m.kcal,
                      ),
                    ),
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
