import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../config/supabase_config.dart';
import '../../repositories/food_repository.dart';
import '../../theme.dart';

class FoodItem {
  final int? mealId;
  final int? foodId;
  final String name;
  final String portion;
  final int? kcal;
  final int? portionGrams;
  final int? proteinG;
  final int? carbsG;
  final int? fatsG;
  final List<String> ingredients;
  final List<String> allergens;
  final bool isEstimate;
  final String insight;
  final String imagePath;
  final IconData icon;

  const FoodItem(
    this.name,
    this.portion,
    this.kcal,
    this.icon, {
    this.mealId,
    this.foodId,
    this.portionGrams,
    this.proteinG,
    this.carbsG,
    this.fatsG,
    this.ingredients = const [],
    this.allergens = const [],
    this.isEstimate = false,
    this.insight = '',
    this.imagePath = '',
  });
}

class FoodSearchSheet extends StatefulWidget {
  const FoodSearchSheet({super.key});

  @override
  State<FoodSearchSheet> createState() => _FoodSearchSheetState();
}

class _FoodSearchSheetState extends State<FoodSearchSheet> {
  final FoodRepository _foodRepo = FoodRepository();
  List<FoodItem> _items = const [];
  bool _loading = true;
  String? _error;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  Future<void> _loadCatalog({String? query}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _foodRepo.getMeals(query: query),
        _foodRepo.getFoodItemsWithNutrients(query: query),
      ]);
      final meals = results[0] as List<MealRecord>;
      final foods = results[1] as List<FoodItemRecord>;

      final combined = <FoodItem>[
        for (final m in meals)
          FoodItem(
            m.mealName.isNotEmpty ? m.mealName : m.dishName,
            m.portionGrams != null
                ? '${m.portionGrams!.round()}g'
                : (m.mealType ?? m.nutritionStatus),
            m.calories?.round(),
            LucideIcons.utensils,
            mealId: m.mealId,
            portionGrams: m.portionGrams?.round(),
            proteinG: m.proteinG?.round(),
            carbsG: m.carbsG?.round(),
            fatsG: m.fatsG?.round(),
            ingredients: m.ingredients,
            allergens: m.allergens,
            isEstimate: m.isEstimate,
            insight: m.insight ?? '',
            imagePath: m.imagePath ?? '',
          ),
        for (final f in foods)
          FoodItem(
            f.foodName,
            f.ediblePortionBasis,
            f.caloriesKcal?.round(),
            LucideIcons.leaf,
            foodId: f.foodId,
            portionGrams: 100,
            proteinG: f.proteinG?.round(),
            carbsG: f.carbsG?.round(),
            fatsG: f.fatsG?.round(),
          ),
      ];

      if (!mounted) return;
      setState(() => _items = combined);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = SupabaseConfig.formatError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final results = q.isEmpty
        ? _items
        : _items.where((f) => f.name.toLowerCase().contains(q)).toList();
    final kb = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: kb),
      child: Container(
        height: MediaQuery.sizeOf(context).height * .8,
        decoration: const BoxDecoration(
          color: C.bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: C.track,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Search food',
                      style: ts(18, w: FontWeight.w800),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(LucideIcons.x, size: 22, color: C.sub),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _q = v),
                onSubmitted: (v) => _loadCatalog(query: v),
                style: ts(14),
                cursorColor: C.green,
                decoration: InputDecoration(
                  hintText: 'Search meals, ingredients...',
                  hintStyle: ts(13, color: C.sub),
                  prefixIcon: const Icon(
                    LucideIcons.search,
                    size: 18,
                    color: C.sub,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: C.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: C.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: C.green, width: 1.5),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _error!,
                              style: ts(13, color: C.red),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : results.isEmpty
                          ? Center(
                              child: Text(
                                q.isEmpty
                                    ? 'No food items in database yet.'
                                    : 'No results for "$_q"',
                                style: ts(13, color: C.sub),
                              ),
                            )
                          : ListView.separated(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 8, 16, 24),
                              itemCount: results.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (_, i) {
                                final f = results[i];
                                return GestureDetector(
                                  onTap: () => Navigator.of(context).pop(f),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: C.border),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: C.greenTint,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Icon(
                                            f.icon,
                                            size: 20,
                                            color: C.green,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                f.name,
                                                style:
                                                    ts(13, w: FontWeight.w700),
                                              ),
                                              Text(
                                                f.portion,
                                                style: ts(11, color: C.sub),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          f.kcal != null ? '${f.kcal}' : '—',
                                          style: ts(15, w: FontWeight.w800),
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          f.kcal != null
                                              ? 'kcal'
                                              : 'unverified',
                                          style: ts(10, color: C.sub),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
