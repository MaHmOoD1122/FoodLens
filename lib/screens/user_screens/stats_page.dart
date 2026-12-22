import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../load_widgets.dart';
import '../../services/local_auth_service.dart';
import '../../state.dart';
import '../../theme.dart';
import '../../widgets.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  int _range = 0;

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: app, builder: (_, __) => _content());

  int _percent(int value, int goal) =>
      goal > 0 ? ((value / goal) * 100).round().clamp(0, 100) : 0;

  Widget _content() {
    final user = LocalAuthService.instance.currentUser;
    final userName = user?.firstName ?? 'User';
    final targetCal = user?.targetCalories ?? 1850;
    final proteinGoal = user?.proteinTargetG ?? 120;
    final carbsGoal = user?.carbsTargetG ?? 210;
    final fatsGoal = user?.fatsTargetG ?? 60;
    final allergies = user?.allergies ?? const <String>[];

    final stats = app.summary(StatsRange.values[_range]);
    final period = StatsRange.values[_range].name;
    final hasData = stats.daysLogged > 0;
    final diff = stats.avgKcal - targetCal;
    // 100 when the daily average is exactly on the calorie target.
    final score = hasData && targetCal > 0
        ? (100 - (diff.abs() / targetCal * 100)).round().clamp(0, 100)
        : 0;
    final onTrack = hasData && diff <= 0;
    final macroKcal =
        stats.avgProtein * 4 + stats.avgCarbs * 4 + stats.avgFats * 9;
    int share(int kcal) =>
        macroKcal == 0 ? 0 : (kcal / macroKcal * 100).round();

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: app.refreshUserData,
        child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          if (app.mealsError != null)
            ErrorBanner(message: app.mealsError!, onRetry: app.loadMeals),
          Row(
            children: [
              Avatar(key: ValueKey(user?.id), size: 36),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Analytics Hub', style: ts(10.5, color: C.sub)),
                  Text(userName, style: ts(16, w: FontWeight.w800)),
                ],
              ),
              const Spacer(),
              const NotifBell(),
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
                      hasData
                          ? 'Calorie target score: $score/100'
                          : 'Log meals to see your score',
                      style: ts(11, w: FontWeight.w700, color: C.green),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                !hasData
                    ? ''
                    : onTrack
                    ? 'On Track'
                    : 'Over Target',
                style: ts(
                  11,
                  w: FontWeight.w800,
                  color: onTrack ? C.green : C.amberDark,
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
                      stats.changeLabel(period),
                      bg: C.greenTint,
                      fg: C.green,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${stats.avgKcal}', style: ts(26, w: FontWeight.w800)),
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
                          !hasData
                              ? 'No meals logged'
                              : diff > 0
                              ? 'Surplus: +$diff kcal/day'
                              : 'Deficit: $diff kcal/day',
                          style: ts(
                            10.5,
                            w: FontWeight.w800,
                            color: diff > 0 ? C.amberDark : C.green,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                WeekBarChart(
                  values: stats.values,
                  labels: stats.labels,
                  goal: targetCal.toDouble(),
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
                  stats.avgProtein,
                  proteinGoal,
                  _percent(stats.avgProtein, proteinGoal),
                ),
                const SizedBox(height: 12),
                _macro(
                  'Carbohydrates',
                  C.orange,
                  stats.avgCarbs,
                  carbsGoal,
                  _percent(stats.avgCarbs, carbsGoal),
                ),
                const SizedBox(height: 12),
                _macro(
                  'Fats',
                  C.blue,
                  stats.avgFats,
                  fatsGoal,
                  _percent(stats.avgFats, fatsGoal),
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
                        _ratio('${share(stats.avgProtein * 4)}% P'),
                        const VerticalDivider(width: 1, color: C.border),
                        _ratio('${share(stats.avgCarbs * 4)}% C'),
                        const VerticalDivider(width: 1, color: C.border),
                        _ratio('${share(stats.avgFats * 9)}% F'),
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
                    Pill(
                      user?.bmiLabel ?? '-',
                      bg: C.greenTint,
                      fg: C.green,
                    ),
                  ],
                ),
                Text('From your profile', style: ts(10.5, color: C.sub)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: C.lavender,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      _bodyBox('Height', '${user?.heightCm.round() ?? 0}', 'cm'),
                      _bodyBox(
                        'Weight',
                        (user?.weightKg ?? 0).toStringAsFixed(1),
                        'kg',
                        highlight: true,
                      ),
                      _bodyBox('BMI', (user?.bmi ?? 0).toStringAsFixed(1), ''),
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
                const IconBox(
                  LucideIcons.shieldCheck,
                  color: C.green,
                  tint: C.greenTint,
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
                        '${stats.warnings} meals logged with an allergy warning this $period',
                        style: ts(10.5, color: C.sub),
                      ),
                      Text(
                        allergies.isNotEmpty
                            ? 'Watching for ${allergies.join(', ')}'
                            : 'No allergens configured',
                        style: ts(10, w: FontWeight.w800, color: C.green),
                      ),
                    ],
                  ),
                ),
                const Icon(LucideIcons.circleCheck, color: C.green, size: 22),
              ],
            ),
          ),
        ],
        ),
      ),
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

  Widget _bodyBox(
    String label,
    String v,
    String unit, {
    bool highlight = false,
  }) => Expanded(
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: highlight ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: highlight ? Border.all(color: C.green.withOpacity(.2)) : null,
      ),
      child: Column(
        children: [
          Text(
            label,
            style: ts(
              10,
              w: highlight ? FontWeight.w800 : FontWeight.w500,
              color: highlight ? C.green : C.sub,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(v, style: ts(17, w: FontWeight.w800)),
              const SizedBox(width: 2),
              Text(unit, style: ts(10, color: C.sub)),
            ],
          ),
        ],
      ),
    ),
  );
}
