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
    final result = await showDialog<_DiaryDialogResult>(
      context: context,
      builder: (_) => _DiaryEntryDialog(existing: existing),
    );
    if (result == null || !mounted) return;

    try {
      if (result.delete && existing?.diaryId != null) {
        await app.deleteMealForCurrentUser(existing!.diaryId!);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Meal entry deleted.')),
        );
        return;
      }

      if (existing?.diaryId != null) {
        await app.updateMealForCurrentUser(
          diaryId: existing!.diaryId!,
          title: result.title,
          mealType: result.mealType,
          kcal: result.kcal,
          grams: result.grams,
          proteinG: result.proteinG,
          carbsG: result.carbsG,
          fatsG: result.fatsG,
        );
      } else {
        await app.logMealForCurrentUser(
          title: result.title,
          mealType: result.mealType,
          kcal: result.kcal,
          grams: result.grams,
          proteinG: result.proteinG,
          carbsG: result.carbsG,
          fatsG: result.fatsG,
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
                        subtitle: _mealSubtitle(m),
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
                        subtitle: _mealSubtitle(m),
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

  String _mealSubtitle(UserMeal m) {
    final base = '${m.mealType} · ${m.timeLabel}';
    if (m.proteinG == null && m.carbsG == null && m.fatsG == null) {
      return base;
    }
    return '$base\nP ${m.proteinG ?? 0}g · C ${m.carbsG ?? 0}g · F ${m.fatsG ?? 0}g';
  }
}

class _DiaryDialogResult {
  final bool delete;
  final String title;
  final String mealType;
  final int? kcal;
  final int? grams;
  final int? proteinG;
  final int? carbsG;
  final int? fatsG;

  const _DiaryDialogResult({
    this.delete = false,
    this.title = '',
    this.mealType = 'Meal',
    this.kcal,
    this.grams,
    this.proteinG,
    this.carbsG,
    this.fatsG,
  });
}

class _DiaryEntryDialog extends StatefulWidget {
  final UserMeal? existing;

  const _DiaryEntryDialog({this.existing});

  @override
  State<_DiaryEntryDialog> createState() => _DiaryEntryDialogState();
}

class _DiaryEntryDialogState extends State<_DiaryEntryDialog> {
  static const _types = ['Breakfast', 'Lunch', 'Dinner', 'Snack', 'Meal'];

  late final TextEditingController _titleCtrl;
  late final TextEditingController _kcalCtrl;
  late final TextEditingController _gramsCtrl;
  late final TextEditingController _proteinCtrl;
  late final TextEditingController _carbsCtrl;
  late final TextEditingController _fatsCtrl;
  late String _mealType;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _kcalCtrl = TextEditingController(text: e?.kcal?.toString() ?? '');
    _gramsCtrl = TextEditingController(text: e?.grams?.toString() ?? '');
    _proteinCtrl = TextEditingController(text: e?.proteinG?.toString() ?? '');
    _carbsCtrl = TextEditingController(text: e?.carbsG?.toString() ?? '');
    _fatsCtrl = TextEditingController(text: e?.fatsG?.toString() ?? '');
    _mealType = _types.contains(e?.mealType) ? e!.mealType : 'Meal';
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _kcalCtrl.dispose();
    _gramsCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatsCtrl.dispose();
    super.dispose();
  }

  int? _parseOptionalInt(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    return int.tryParse(trimmed);
  }

  void _save() {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Please enter a meal name.');
      return;
    }
    Navigator.of(context).pop(
      _DiaryDialogResult(
        title: title,
        mealType: _mealType,
        kcal: _parseOptionalInt(_kcalCtrl.text),
        grams: _parseOptionalInt(_gramsCtrl.text),
        proteinG: _parseOptionalInt(_proteinCtrl.text),
        carbsG: _parseOptionalInt(_carbsCtrl.text),
        fatsG: _parseOptionalInt(_fatsCtrl.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? 'Edit meal entry' : 'Add meal entry'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'Meal name'),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _mealType,
              decoration: const InputDecoration(labelText: 'Type'),
              items: [
                for (final t in _types)
                  DropdownMenuItem(value: t, child: Text(t)),
              ],
              onChanged: (v) => setState(() => _mealType = v ?? 'Meal'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _kcalCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Calories'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _gramsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Portion (g)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _proteinCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Protein (g)'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _carbsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Carbs (g)'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _fatsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Fats (g)'),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: ts(12, color: C.red, w: FontWeight.w600)),
            ],
          ],
        ),
      ),
      actions: [
        if (widget.existing?.diaryId != null)
          TextButton(
            onPressed: () => Navigator.of(context).pop(
              const _DiaryDialogResult(delete: true),
            ),
            child: const Text('Delete', style: TextStyle(color: C.red)),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
