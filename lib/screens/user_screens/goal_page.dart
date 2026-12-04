import 'package:flutter/material.dart';

import '../../models.dart';
import '../../theme.dart';
import 'body_profile_page.dart';

class GoalPage extends StatefulWidget {
  final OnboardingData data;
  const GoalPage({super.key, required this.data});

  @override
  State<GoalPage> createState() => _GoalPageState();
}

class _GoalPageState extends State<GoalPage> {
  OnboardingData get d => widget.data;

  String _formatNumber(int value) {
    final absVal = value.abs().toString();
    final buf = StringBuffer();
    for (int i = 0; i < absVal.length; i++) {
      if (i > 0 && (absVal.length - i) % 3 == 0) {
        buf.write(',');
      }
      buf.write(absVal[i]);
    }
    return value < 0 ? '-${buf.toString()}' : buf.toString();
  }

  Widget _goalCard({
    required Widget child,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? C.green : C.cardBorder,
              width: selected ? 1.6 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(selected ? 0.04 : 0.02),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _selectionIndicator(bool selected) {
    if (selected) {
      return Container(
        width: 24,
        height: 24,
        decoration: const BoxDecoration(color: C.green, shape: BoxShape.circle),
        child: const Icon(Icons.check_rounded, color: Colors.white, size: 15),
      );
    }
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: C.border, width: 1.8),
      ),
    );
  }

  Widget _buildStepHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: C.cardBorder),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                size: 18,
                color: C.text,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Row(
              children: List.generate(4, (i) {
                final active = i < 2;
                return Expanded(
                  child: Container(
                    height: 4,
                    margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
                    decoration: BoxDecoration(
                      color: active ? C.green : C.lavender,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: C.cardBorder),
            ),
            child: Text(
              '2 / 4',
              style: ts(11.5, w: FontWeight.w700, color: C.sub),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivitySelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: C.lavender,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final a in activityLevels) ...[
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => d.activity = a),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: d.activity == a ? C.navy : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    a.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(
                      12.5,
                      w: d.activity == a ? FontWeight.w700 : FontWeight.w500,
                      color: d.activity == a ? Colors.white : C.sub,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTargetCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: C.navy,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: C.navy.withOpacity(0.18),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recommended daily target',
                  style: ts(11.5, w: FontWeight.w500, color: Colors.white70),
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _formatNumber(d.targetCalories),
                      style: ts(28, w: FontWeight.w900, color: Colors.white),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'kcal',
                      style: ts(12, w: FontWeight.w500, color: Colors.white70),
                    ),
                  ],
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => setState(() => d.calorieAdjust -= 50),
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: Color(0xFF3A4152),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.remove_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => setState(() => d.calorieAdjust += 50),
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: C.green,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildStepHeader(context),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "What's your main goal?",
                      style: ts(24, w: FontWeight.w800, color: C.text),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "We'll personalize your daily calorie target around it.",
                      style: ts(12.5, color: C.sub),
                    ),
                    const SizedBox(height: 18),
                    for (final g in goals)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _goalCard(
                          selected: d.goal == g,
                          onTap: () => setState(() => d.goal = g),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: g.color.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(g.icon, color: g.color, size: 20),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      g.title,
                                      style: ts(
                                        14,
                                        w: FontWeight.w700,
                                        color: C.text,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      g.subtitle,
                                      style: ts(12, color: C.sub),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              _selectionIndicator(d.goal == g),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      'Activity level',
                      style: ts(13, w: FontWeight.w700, color: C.text),
                    ),
                    const SizedBox(height: 10),
                    _buildActivitySelector(),
                    const SizedBox(height: 16),
                    _buildTargetCard(),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: C.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => BodyProfilePage(data: d)),
                  ),
                  child: Text(
                    'Continue',
                    style: ts(15, w: FontWeight.w700, color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
