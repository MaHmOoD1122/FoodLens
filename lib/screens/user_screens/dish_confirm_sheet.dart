import 'package:flutter/material.dart';

import '../../services/allergen_scan_service.dart';
import '../../theme.dart';

/// What the user chose. [dish] is null when none of the guesses was right.
class DishChoice {
  const DishChoice(this.dish);
  final ScanEvaluationResult? dish;
}

/// Asks which of the AI's guesses is the real dish.
class DishConfirmSheet extends StatelessWidget {
  const DishConfirmSheet({super.key, required this.result});

  final MealScanResult result;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .85,
      ),
      decoration: const BoxDecoration(
        color: C.bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: C.track,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('Which dish is this?', style: ts(18, w: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                result.lowConfidence
                    ? "The AI isn't sure about this photo. Please check carefully."
                    : 'Confirm the dish before you log it.',
                style: ts(
                  12.5,
                  color: result.lowConfidence ? C.amberDark : C.sub,
                ),
              ),
              const SizedBox(height: 14),
              for (final dish in result.candidates) ...[
                _DishTile(
                  dish: dish,
                  onTap: () => Navigator.of(context).pop(DishChoice(dish)),
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () =>
                      Navigator.of(context).pop(const DishChoice(null)),
                  icon: const Icon(Icons.search_rounded, size: 18),
                  label: const Text('None of these, search instead'),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                result.disclaimer,
                style: ts(11, color: C.sub, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DishTile extends StatelessWidget {
  const _DishTile({required this.dish, required this.onTap});

  final ScanEvaluationResult dish;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final meal = dish.meal;
    final conflict = dish.hasAllergyConflict;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: conflict ? C.redBorder : C.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(meal.dishName, style: ts(14.5, w: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(
                      '${meal.calories} kcal · ${meal.portionGrams}g'
                      '${meal.isNutritionEstimate ? ' · estimate' : ''}',
                      style: ts(12, color: C.sub),
                    ),
                    if (meal.typicalAllergens.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        'May contain: ${meal.typicalAllergens.join(', ')}',
                        style: ts(
                          11.5,
                          w: conflict ? FontWeight.w800 : FontWeight.w500,
                          color: conflict ? C.redDark : C.subDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${meal.matchPercent.toStringAsFixed(meal.matchPercent < 1 ? 1 : 0)}%',
                style: ts(14, w: FontWeight.w800, color: C.green),
              ),
              const Icon(Icons.chevron_right_rounded, color: C.sub),
            ],
          ),
        ),
      ),
    );
  }
}
