import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../load_widgets.dart';
import '../../models.dart';
import '../../services/api_service.dart';
import '../../services/local_auth_service.dart';
import '../../theme.dart';
import '../../widgets.dart';
import '../auth/login.dart';

class ProfileData {
  final String fullName;
  final int age;
  final int heightCm;
  final String weightKg;
  final String bmiVal;
  final String bmiLabel;
  final String goalSubtitle;
  final int targetCal;
  final String calibrationLabel;
  final int proteinPct;
  final int carbsPct;
  final int fatsPct;
  final int proteinTarget;
  final int carbsTarget;
  final int fatsTarget;
  final String allergenTitle;
  final String allergenSubtitle;
  final String allergenBadge;
  final bool hasAllergies;
  final String scannerNote;
  final String appleHealthStatus;
  final bool appleHealthConnected;
  final String scannerHudStatus;
  final String dietaryFocus;
  final bool mealReminders;

  const ProfileData({
    required this.fullName,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.bmiVal,
    required this.bmiLabel,
    required this.goalSubtitle,
    required this.targetCal,
    required this.calibrationLabel,
    required this.proteinPct,
    required this.carbsPct,
    required this.fatsPct,
    required this.proteinTarget,
    required this.carbsTarget,
    required this.fatsTarget,
    required this.allergenTitle,
    required this.allergenSubtitle,
    required this.allergenBadge,
    required this.hasAllergies,
    required this.scannerNote,
    required this.appleHealthStatus,
    required this.appleHealthConnected,
    required this.scannerHudStatus,
    required this.dietaryFocus,
    required this.mealReminders,
  });

  factory ProfileData.fromUser(AppUser u) {
    final kcal = u.proteinTargetG * 4 + u.carbsTargetG * 4 + u.fatsTargetG * 9;
    int pct(int macroKcal) =>
        kcal == 0 ? 1 : (macroKcal / kcal * 100).round().clamp(1, 100);
    final hasAllergies = !u.noAllergies && u.allergies.isNotEmpty;
    return ProfileData(
      fullName: u.fullName,
      age: u.age,
      heightCm: u.heightCm.round(),
      weightKg: u.weightKg.toStringAsFixed(1),
      bmiVal: u.bmi.toStringAsFixed(1),
      bmiLabel: u.bmiLabel,
      goalSubtitle: 'Goal: ${u.goalTitle}',
      targetCal: u.targetCalories,
      calibrationLabel: u.doctorName == null
          ? 'Self-managed'
          : 'With ${u.doctorName}',
      proteinPct: pct(u.proteinTargetG * 4),
      carbsPct: pct(u.carbsTargetG * 4),
      fatsPct: pct(u.fatsTargetG * 9),
      proteinTarget: u.proteinTargetG,
      carbsTarget: u.carbsTargetG,
      fatsTarget: u.fatsTargetG,
      allergenTitle: hasAllergies
          ? u.allergies.join(', ')
          : 'No allergies declared',
      allergenSubtitle: hasAllergies
          ? 'Scan warnings active'
          : 'Scans show typical allergens only',
      allergenBadge: hasAllergies ? 'Active' : 'None',
      hasAllergies: hasAllergies,
      scannerNote:
          'The AI recognizes dishes, not ingredients. Always check before eating.',
      appleHealthStatus: 'Not connected',
      appleHealthConnected: false,
      scannerHudStatus: 'Active',
      dietaryFocus: u.goalTitle,
      mealReminders: false,
    );
  }
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _reminders = false;
  String? _error;

  Future<void> _refresh() async {
    String? error;
    try {
      await LocalAuthService.instance.refreshMe();
    } catch (e) {
      error = apiErrorText(e);
    }
    if (mounted) setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LocalAuthService.instance,
    builder: (context, _) {
      final user = LocalAuthService.instance.currentUser;
      if (user == null) return const SizedBox.shrink();
      return _content(context, ProfileData.fromUser(user));
    },
  );

  Widget _content(BuildContext context, ProfileData data) {
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: [
          if (_error != null) ErrorBanner(message: _error!, onRetry: _refresh),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text('Profile', style: ts(22, w: FontWeight.w800))],
          ),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: C.green, width: 2),
                      ),
                      child: Avatar(key: ValueKey(data.fullName), size: 80),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 2,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: C.green,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          LucideIcons.camera,
                          color: Colors.white,
                          size: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(data.fullName, style: ts(18, w: FontWeight.w800)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _metric('Age', '${data.age}', 'yrs'),
                    _metric('Height', '${data.heightCm}', 'cm'),
                    _metric('Weight', data.weightKg, 'kg'),
                    _metric(
                      'BMI',
                      data.bmiVal,
                      data.bmiLabel,
                      green: data.bmiLabel == 'Healthy',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              children: [
                Row(
                  children: [
                    const IconBox(
                      LucideIcons.flame,
                      color: C.orange,
                      tint: C.orangeTint,
                      size: 36,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nutrition Targets',
                            style: ts(14, w: FontWeight.w800),
                          ),
                          Text(
                            data.goalSubtitle,
                            style: ts(10.5, color: C.sub),
                          ),
                        ],
                      ),
                    ),
                    const Icon(LucideIcons.pencil, size: 18, color: C.green),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: C.lavender,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Daily Calorie Target',
                        style: ts(12, w: FontWeight.w600, color: C.sub),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '${data.targetCal}',
                            style: ts(22, w: FontWeight.w800, color: C.green),
                          ),
                          const SizedBox(width: 4),
                          Text('kcal / day', style: ts(10, color: C.sub)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Macro Distribution', style: ts(11, color: C.sub)),
                    Text(
                      data.calibrationLabel,
                      style: ts(11, w: FontWeight.w800, color: C.green),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 8,
                    child: Row(
                      children: [
                        Expanded(
                          flex: data.proteinPct,
                          child: Container(color: C.green),
                        ),
                        Expanded(
                          flex: data.carbsPct,
                          child: Container(color: C.orange),
                        ),
                        Expanded(
                          flex: data.fatsPct,
                          child: Container(color: C.blue),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _legend(
                      C.green,
                      '${data.proteinPct}% Protein',
                      '${data.proteinTarget}g target',
                    ),
                    _legend(
                      C.orange,
                      '${data.carbsPct}% Carbs',
                      '${data.carbsTarget}g target',
                    ),
                    _legend(
                      C.blue,
                      '${data.fatsPct}% Fats',
                      '${data.fatsTarget}g target',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              children: [
                Row(
                  children: [
                    const IconBox(
                      LucideIcons.shieldAlert,
                      color: C.red,
                      tint: C.redTint,
                      size: 36,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Allergen Guard',
                        style: ts(14, w: FontWeight.w800),
                      ),
                    ),
                    Text(
                      'Manage',
                      style: ts(12, w: FontWeight.w700, color: C.green),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: data.hasAllergies ? C.redTint : C.greenTint,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: data.hasAllergies
                          ? C.red.withOpacity(.2)
                          : C.green.withOpacity(.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        data.hasAllergies
                            ? LucideIcons.triangleAlert
                            : LucideIcons.shieldCheck,
                        color: data.hasAllergies ? C.red : C.green,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              data.allergenTitle,
                              style: ts(
                                12,
                                w: FontWeight.w800,
                                color: data.hasAllergies ? C.red : C.green,
                              ),
                            ),
                            Text(
                              data.allergenSubtitle,
                              style: ts(
                                10,
                                color: data.hasAllergies
                                    ? C.red.withOpacity(.8)
                                    : C.sub,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Pill(
                        data.allergenBadge,
                        bg: data.hasAllergies ? C.red : C.green,
                        fg: Colors.white,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      LucideIcons.circleCheck,
                      color: C.green,
                      size: 15,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        data.scannerNote,
                        style: ts(10.5, color: C.sub),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Connected Devices & AI',
                  style: ts(14, w: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const IconBox(
                      LucideIcons.heartPulse,
                      color: C.blue,
                      tint: C.blueTint,
                      size: 34,
                      radius: 17,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Apple Health',
                            style: ts(12, w: FontWeight.w800),
                          ),
                          Text(
                            'Bi-directional calorie & burn sync',
                            style: ts(10, color: C.sub),
                          ),
                        ],
                      ),
                    ),
                    Pill(
                      data.appleHealthStatus,
                      bg: data.appleHealthConnected ? C.greenTint : C.track,
                      fg: data.appleHealthConnected ? C.green : C.sub,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const IconBox(
                      LucideIcons.focus,
                      color: C.blue,
                      tint: C.blueTint,
                      size: 34,
                      radius: 17,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AI Scanner HUD',
                            style: ts(12, w: FontWeight.w800),
                          ),
                          Text(
                            'Ultra-precise neural reticle',
                            style: ts(10, color: C.sub),
                          ),
                        ],
                      ),
                    ),
                    Text(data.scannerHudStatus, style: ts(10, color: C.sub)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Preferences & Account',
                  style: ts(14, w: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                _row(
                  LucideIcons.utensils,
                  'Dietary Focus',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(data.dietaryFocus, style: ts(11, color: C.sub)),
                      const Icon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: C.sub,
                      ),
                    ],
                  ),
                ),
                _row(
                  LucideIcons.bell,
                  'Meal Reminders',
                  trailing: Switch(
                    value: _reminders,
                    activeColor: Colors.white,
                    activeTrackColor: C.green,
                    onChanged: (v) => setState(() => _reminders = v),
                  ),
                ),
                _row(
                  LucideIcons.shield,
                  'Privacy & HIPAA Data',
                  trailing: const Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: C.sub,
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    LocalAuthService.instance.logout();
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (_) => false,
                    );
                  },
                  child: _row(LucideIcons.logOut, 'Log Out', color: C.red),
                ),
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _metric(String label, String v, String unit, {bool green = false}) =>
      Expanded(
        child: Column(
          children: [
            Text(label, style: ts(10.5, color: C.sub)),
            const SizedBox(height: 2),
            Text(v, style: ts(17, w: FontWeight.w800)),
            Text(
              unit,
              style: ts(
                10,
                w: green ? FontWeight.w800 : FontWeight.w500,
                color: green ? C.green : C.sub,
              ),
            ),
          ],
        ),
      );

  Widget _legend(Color c, String a, String b) => Expanded(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: 5),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(a, style: ts(10, w: FontWeight.w800)),
            Text(b, style: ts(9, color: C.sub)),
          ],
        ),
      ],
    ),
  );

  Widget _row(
    IconData icon,
    String label, {
    Widget? trailing,
    Color color = C.text,
  }) => SizedBox(
    height: 46,
    child: Row(
      children: [
        Icon(icon, size: 19, color: color == C.red ? C.red : C.sub),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: ts(12.5, w: FontWeight.w600, color: color),
          ),
        ),
        if (trailing != null) trailing,
      ],
    ),
  );
}
