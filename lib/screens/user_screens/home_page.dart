import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../services/local_auth_service.dart';
import '../../state.dart';
import '../../theme.dart';
import 'notifications_sheet.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onSeeAll;
  final VoidCallback? onScan;

  const HomeScreen({super.key, this.onSeeAll, this.onScan});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _selectedDayIndex;
  late List<DateTime> _weekDates;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _weekDates = List<DateTime>.generate(
      6,
      (i) => today.subtract(Duration(days: 5 - i)),
    );
    _selectedDayIndex = 5;
    app.loadCurrentUserMeals();
  }

  String _dayShortName(DateTime d) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[d.weekday - 1];
  }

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

        final selectedDate = _weekDates[_selectedDayIndex];
        final meals = app.mealsForDate(selectedDate);
        final eatenCal = meals.fold<int>(0, (sum, m) => sum + (m.kcal ?? 0));
        final burnedCal = app.burnedCaloriesToday;
        final proteinEaten =
            meals.fold<int>(0, (sum, m) => sum + (m.proteinG ?? 0));
        final carbsEaten =
            meals.fold<int>(0, (sum, m) => sum + (m.carbsG ?? 0));
        final fatsEaten = meals.fold<int>(0, (sum, m) => sum + (m.fatsG ?? 0));

        return SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () async {
              await Future.wait([
                LocalAuthService.instance.refreshCurrentUser(),
                app.loadCurrentUserMeals(),
              ]);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                _buildHeader(userName),
                const SizedBox(height: 14),
                _buildWeekStrip(),
                const SizedBox(height: 14),
                _buildCalorieCard(
                  eatenCal: eatenCal,
                  targetCal: targetCal,
                  burnedCal: burnedCal,
                  proteinEaten: proteinEaten,
                  proteinGoal: proteinGoal,
                  carbsEaten: carbsEaten,
                  carbsGoal: carbsGoal,
                  fatsEaten: fatsEaten,
                  fatsGoal: fatsGoal,
                ),
                const SizedBox(height: 18),
                _buildMealsSection(meals, selectedDate),
                const SizedBox(height: 14),
                _buildSmartScanCard(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(String userName) {
    return Row(
      children: [
        CircleAvatar(
          radius: 21,
          backgroundColor: C.lavender,
          child: const Icon(LucideIcons.user, color: C.text, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Good morning', style: ts(11.5, color: C.sub)),
              Text(
                userName,
                style: ts(17, w: FontWeight.w800, color: C.text),
              ),
            ],
          ),
        ),
        InkWell(
          onTap: () => showUserNotificationsSheet(context),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: C.cardBorder),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Icon(LucideIcons.bell, size: 19, color: C.text),
                if (hasUserNotifications())
                  Positioned(
                    right: 9,
                    top: 9,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: C.orange,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWeekStrip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: C.cardBorder),
      ),
      child: Row(
        children: List.generate(_weekDates.length, (index) {
          final item = _weekDates[index];
          final selected = index == _selectedDayIndex;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedDayIndex = index),
              behavior: HitTestBehavior.opaque,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? C.green : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Text(
                      _dayShortName(item),
                      style: ts(
                        11,
                        w: FontWeight.w600,
                        color: selected ? Colors.white : C.sub,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.day}',
                      style: ts(
                        13,
                        w: FontWeight.w800,
                        color: selected ? Colors.white : C.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildCalorieCard({
    required int eatenCal,
    required int targetCal,
    required int burnedCal,
    required int proteinEaten,
    required int proteinGoal,
    required int carbsEaten,
    required int carbsGoal,
    required int fatsEaten,
    required int fatsGoal,
  }) {
    final progress = targetCal > 0
        ? (eatenCal / targetCal).clamp(0.0, 1.0)
        : 0.0;
    final remainingCal = (targetCal - eatenCal).clamp(0, 99999);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: C.cardBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 148,
                height: 148,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 140,
                      height: 140,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 12,
                        strokeCap: StrokeCap.round,
                        backgroundColor: C.lavender,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          C.green,
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$eatenCal',
                          style: ts(25, w: FontWeight.w900, color: C.text),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'of $targetCal kcal',
                          style: ts(11.5, color: C.sub),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    _buildSummaryStat(
                      icon: LucideIcons.flag,
                      iconColor: C.green,
                      tintColor: C.greenTint,
                      label: 'Remaining',
                      value: '$remainingCal',
                    ),
                    const SizedBox(height: 14),
                    _BurnedStat(burnedKcal: burnedCal),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _buildMacroBar(
                  label: 'Protein ',
                  current: '$proteinEaten',
                  target: '/${proteinGoal}g',
                  accent: C.green,
                  ratio: proteinGoal > 0 ? proteinEaten / proteinGoal : 0,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMacroBar(
                  label: 'Carbs ',
                  current: '$carbsEaten',
                  target: '/${carbsGoal}g',
                  accent: C.orange,
                  ratio: carbsGoal > 0 ? carbsEaten / carbsGoal : 0,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMacroBar(
                  label: 'Fats ',
                  current: '$fatsEaten',
                  target: '/${fatsGoal}g',
                  accent: C.blue,
                  ratio: fatsGoal > 0 ? fatsEaten / fatsGoal : 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryStat({
    required IconData icon,
    required Color iconColor,
    required Color tintColor,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: tintColor,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 17, color: iconColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: ts(11.5, color: C.sub)),
              const SizedBox(height: 1),
              RichText(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: value,
                      style: ts(16, w: FontWeight.w800, color: C.text),
                    ),
                    TextSpan(
                      text: ' kcal',
                      style: ts(11, color: C.sub),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMacroBar({
    required String label,
    required String current,
    required String target,
    required Color accent,
    required double ratio,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          text: TextSpan(
            children: [
              TextSpan(
                text: label,
                style: ts(11, w: FontWeight.w700, color: C.text),
              ),
              TextSpan(
                text: current,
                style: ts(11, w: FontWeight.w800, color: accent),
              ),
              TextSpan(
                text: target,
                style: ts(10.5, color: C.sub),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0),
            minHeight: 5,
            backgroundColor: C.track,
            valueColor: AlwaysStoppedAnimation<Color>(accent),
          ),
        ),
      ],
    );
  }

  Widget _buildMealsSection(List<UserMeal> meals, DateTime selectedDate) {
    final now = DateTime.now();
    final isToday = selectedDate.year == now.year &&
        selectedDate.month == now.month &&
        selectedDate.day == now.day;
    final headerTitle = isToday
        ? "Today's meals"
        : '${_dayShortName(selectedDate)} ${selectedDate.day} meals';
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              headerTitle,
              style: ts(17, w: FontWeight.w800, color: C.text),
            ),
            GestureDetector(
              onTap: widget.onSeeAll,
              child: Text(
                'See all',
                style: ts(12.5, w: FontWeight.w700, color: C.green),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (app.isLoadingMeals && meals.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (app.mealsError != null && meals.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: C.redAlertBorder),
            ),
            child: Text(
              'Could not load meals: ${app.mealsError}',
              style: ts(12, color: C.red),
            ),
          )
        else if (meals.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: C.cardBorder),
            ),
            child: Column(
              children: [
                Text(
                  'No meals logged yet',
                  style: ts(14, w: FontWeight.w700, color: C.text),
                ),
                const SizedBox(height: 4),
                Text(
                  'Scan a meal with Foodlens AI to start tracking.',
                  style: ts(12, color: C.sub),
                ),
              ],
            ),
          )
        else
          for (int i = 0; i < meals.length; i++) ...[
            _buildMealTile(meals[i]),
            if (i != meals.length - 1) const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _buildMealTile(UserMeal meal) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: meal.hasAllergyWarning ? C.redAlertBorder : C.cardBorder,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: meal.hasAllergyWarning ? C.redTint : C.greenTint,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              meal.hasAllergyWarning
                  ? Icons.warning_amber_rounded
                  : LucideIcons.utensils,
              size: 20,
              color: meal.hasAllergyWarning ? C.red : C.green,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  meal.title,
                  style: ts(13.5, w: FontWeight.w700, color: C.text),
                ),
                const SizedBox(height: 2),
                Text(
                  '${meal.mealType} · ${meal.timeLabel}',
                  style: ts(11.5, color: C.sub),
                ),
                if (meal.proteinG != null ||
                    meal.carbsG != null ||
                    meal.fatsG != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'P ${meal.proteinG ?? 0}g · C ${meal.carbsG ?? 0}g · F ${meal.fatsG ?? 0}g',
                    style: ts(10.5, w: FontWeight.w600, color: C.sub),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                meal.kcal != null ? '${meal.kcal}' : '—',
                style: ts(15, w: FontWeight.w800, color: C.text),
              ),
              Text(
                meal.kcal != null ? 'kcal' : 'unverified',
                style: ts(10.5, color: C.sub),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSmartScanCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: C.greenTint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: C.greenBadge),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: C.green,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              LucideIcons.sparkles,
              size: 18,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Smart Meal Logging',
                  style: ts(13, w: FontWeight.w800, color: C.text),
                ),
                const SizedBox(height: 2),
                Text(
                  'Snap a photo to analyze & log your meal',
                  style: ts(11, color: C.sub),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: widget.onScan,
            child: Text(
              'Try Scan',
              style: ts(12, w: FontWeight.w800, color: C.green),
            ),
          ),
        ],
      ),
    );
  }
}

class _BurnedStat extends StatelessWidget {
  final int burnedKcal;

  const _BurnedStat({required this.burnedKcal});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: C.orangeTint,
            borderRadius: BorderRadius.circular(11),
          ),
          child: const Icon(LucideIcons.flame, size: 17, color: C.orange),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Burned', style: ts(11.5, color: C.sub)),
              const SizedBox(height: 1),
              RichText(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: '$burnedKcal',
                      style: ts(16, w: FontWeight.w800, color: C.text),
                    ),
                    TextSpan(
                      text: ' kcal',
                      style: ts(11, color: C.sub),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}


