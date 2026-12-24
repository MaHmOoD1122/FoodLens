import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../services/local_auth_service.dart';
import '../../state.dart';
import '../../theme.dart';
import '../../widgets.dart';
import 'notifications_sheet.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  int _range = 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, LocalAuthService.instance]),
      builder: (context, _) {
        final user = LocalAuthService.instance.currentUser;
        final userName = user?.firstName ?? 'User';
        final targetCal = user?.targetCalories ?? 2000;
        final proteinGoal = user?.proteinTargetG ?? 150;
        final carbsGoal = user?.carbsTargetG ?? 225;
        final fatsGoal = user?.fatsTargetG ?? 56;
        final allergies = user?.allergies ?? const <String>[];
        final range = switch (_range) {
          1 => StatsRange.month,
          2 => StatsRange.year,
          _ => StatsRange.week,
        };
        final rangeMeals = app.mealsInRange(range);
        final series = app.diarySeriesForRange(range);
        final avgCal = app.dailyAverageCaloriesForRange(range).round();
        final delta = avgCal - targetCal;
        final macroAvg = app.dailyAverageMacrosForRange(range);
        final avgP = macroAvg.protein;
        final avgC = macroAvg.carbs;
        final avgF = macroAvg.fats;
        final macroTotal = avgP + avgC + avgF;
        final pRatio = macroTotal == 0 ? 0 : ((avgP / macroTotal) * 100).round();
        final cRatio = macroTotal == 0 ? 0 : ((avgC / macroTotal) * 100).round();
        final fRatio = macroTotal == 0 ? 0 : (100 - pRatio - cRatio).clamp(0, 100);
        final allergyExposures =
            rangeMeals.where((m) => m.hasAllergyWarning).length;
        final weightText = (user?.weightKg ?? 0).toStringAsFixed(1);

        return SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: app.loadCurrentUserMeals,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                Row(
                  children: [
                    const Avatar(size: 36),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Analytics Hub', style: ts(10.5, color: C.sub)),
                        Text(userName, style: ts(16, w: FontWeight.w800)),
                      ],
                    ),
                    const Spacer(),
                    NotifBell(
                      hasDot: hasUserNotifications(),
                      onTap: () => showUserNotificationsSheet(context),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Statistics', style: ts(22, w: FontWeight.w800)),
                    SegToggle(
                      items: const ['Week', 'Month', 'Year'],
                      index: _range,
                      onChanged: (i) => setState(() => _range = i),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: C.greenTint,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: C.green.withOpacity(.25)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.circleCheck,
                            size: 14,
                            color: C.green,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Logged meals: ${rangeMeals.length}',
                            style: ts(11, w: FontWeight.w700, color: C.green),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      avgCal == 0
                          ? 'No logs yet'
                          : (avgCal <= targetCal ? 'On Track' : 'Over Target'),
                      style: ts(
                        11,
                        w: FontWeight.w800,
                        color: avgCal <= targetCal ? C.green : C.orange,
                      ),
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
                            app.deltaLabelForRange(range),
                            bg: C.greenTint,
                            fg: C.green,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('$avgCal', style: ts(26, w: FontWeight.w800)),
                          const SizedBox(width: 4),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('kcal', style: ts(12, color: C.sub)),
                          ),
                          const Spacer(),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'Target baseline: $targetCal kcal',
                                style: ts(10, color: C.sub),
                              ),
                              Text(
                                avgCal == 0
                                    ? 'Start logging meals'
                                    : 'Balance: ${delta > 0 ? '+' : ''}$delta kcal/day',
                                style: ts(
                                  10.5,
                                  w: FontWeight.w800,
                                  color: delta <= 0 ? C.green : C.orange,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      WeekBarChart(
                        values: series,
                        goal: targetCal.toDouble(),
                        selected: series.isEmpty ? 0 : series.length - 1,
                        height: 150,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Macronutrient Balance',
                            style: ts(14, w: FontWeight.w800),
                          ),
                          Text('Avg / Day', style: ts(10, color: C.sub)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _macro(
                        'Protein',
                        C.green,
                        avgP,
                        proteinGoal,
                        proteinGoal > 0
                            ? ((avgP / proteinGoal) * 100).round().clamp(0, 100)
                            : 0,
                      ),
                      const SizedBox(height: 12),
                      _macro(
                        'Carbohydrates',
                        C.orange,
                        avgC,
                        carbsGoal,
                        carbsGoal > 0
                            ? ((avgC / carbsGoal) * 100).round().clamp(0, 100)
                            : 0,
                      ),
                      const SizedBox(height: 12),
                      _macro(
                        'Fats',
                        C.blue,
                        avgF,
                        fatsGoal,
                        fatsGoal > 0
                            ? ((avgF / fatsGoal) * 100).round().clamp(0, 100)
                            : 0,
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.only(top: 12),
                        decoration: const BoxDecoration(
                          border: Border(top: BorderSide(color: C.border)),
                        ),
                        child: IntrinsicHeight(
                          child: Row(
                            children: [
                              _ratio('$pRatio% P'),
                              const VerticalDivider(width: 1, color: C.border),
                              _ratio('$cRatio% C'),
                              const VerticalDivider(width: 1, color: C.border),
                              _ratio('$fRatio% F'),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Body Snapshot', style: ts(14, w: FontWeight.w800)),
                          Pill(user?.bmiLabel ?? 'Healthy', bg: C.greenTint, fg: C.green),
                        ],
                      ),
                      Text(
                        'Current profile measurements',
                        style: ts(10.5, color: C.sub),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: C.lavender,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            _weightBox(
                              'Height',
                              '${(user?.heightCm ?? 0).round()}',
                              false,
                              unit: 'cm',
                            ),
                            _weightBox('Current', weightText, true),
                            _weightBox(
                              'BMI',
                              (user?.bmi ?? 0).toStringAsFixed(1),
                              false,
                              unit: '',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Row(
                    children: [
                      IconBox(
                        LucideIcons.shieldCheck,
                        color: allergyExposures == 0 ? C.green : C.red,
                        tint: allergyExposures == 0 ? C.greenTint : C.redTint,
                        size: 42,
                        radius: 21,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Allergen Guard', style: ts(13, w: FontWeight.w800)),
                            Text(
                              '$allergyExposures allergen exposures flagged in logs',
                              style: ts(10.5, color: C.sub),
                            ),
                            Text(
                              allergies.isNotEmpty
                                  ? '${allergies.join(', ')} protected'
                                  : 'No allergens configured',
                              style: ts(10, w: FontWeight.w800, color: C.green),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        allergyExposures == 0
                            ? LucideIcons.circleCheck
                            : LucideIcons.triangleAlert,
                        color: allergyExposures == 0 ? C.green : C.red,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _macro(String label, Color c, int cur, int goal, int pct) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: c, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(label, style: ts(12, w: FontWeight.w700)),
            ],
          ),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${cur}g',
                  style: ts(11.5, w: FontWeight.w800),
                ),
                TextSpan(
                  text: ' / ${goal}g target ($pct%)',
                  style: ts(10.5, color: C.sub),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      ProgressBar(value: pct / 100, color: c, height: 8),
    ],
  );

  Widget _ratio(String v) => Expanded(
    child: Column(
      children: [
        Text('Ratio', style: ts(10, color: C.sub)),
        const SizedBox(height: 2),
        Text(v, style: ts(13, w: FontWeight.w800)),
      ],
    ),
  );

  Widget _weightBox(String label, String v, bool hi, {String unit = 'kg'}) =>
      Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: hi ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: hi ? Border.all(color: C.green.withOpacity(.2)) : null,
          ),
          child: Column(
            children: [
              Text(
                label,
                style: ts(
                  10,
                  w: hi ? FontWeight.w800 : FontWeight.w500,
                  color: hi ? C.green : C.sub,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(v, style: ts(17, w: FontWeight.w800)),
                  if (unit.isNotEmpty) ...[
                    const SizedBox(width: 2),
                    Text(unit, style: ts(10, color: C.sub)),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
}
