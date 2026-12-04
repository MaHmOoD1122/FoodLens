import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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

  factory ProfileData.fromJson(Map<String, dynamic> json) {
    return ProfileData(
      fullName: json['fullName'] as String? ?? 'Alex Johnson',
      age: (json['age'] as num?)?.toInt() ?? 28,
      heightCm: (json['heightCm'] as num?)?.toInt() ?? 178,
      weightKg: (json['weightKg'] as num?)?.toStringAsFixed(1) ?? '74.5',
      bmiVal: (json['bmi'] as num?)?.toStringAsFixed(1) ?? '23.5',
      bmiLabel: json['bmiLabel'] as String? ?? 'Healthy',
      goalSubtitle:
          json['goalSubtitle'] as String? ??
          'Goal: Lose Weight (Gentle deficit)',
      targetCal: (json['targetCalories'] as num?)?.toInt() ?? 1850,
      calibrationLabel:
          json['calibrationLabel'] as String? ?? '100% Calibrated',
      proteinPct: (json['proteinPct'] as num?)?.toInt() ?? 30,
      carbsPct: (json['carbsPct'] as num?)?.toInt() ?? 45,
      fatsPct: (json['fatsPct'] as num?)?.toInt() ?? 25,
      proteinTarget: (json['proteinTargetG'] as num?)?.toInt() ?? 139,
      carbsTarget: (json['carbsTargetG'] as num?)?.toInt() ?? 208,
      fatsTarget: (json['fatsTargetG'] as num?)?.toInt() ?? 51,
      allergenTitle: json['allergenTitle'] as String? ?? 'Peanuts & Tree Nuts',
      allergenSubtitle:
          json['allergenSubtitle'] as String? ?? 'Strict Scan Alert Active',
      allergenBadge: json['allergenBadge'] as String? ?? 'Lethal',
      hasAllergies: json['hasAllergies'] as bool? ?? true,
      scannerNote:
          json['scannerNote'] as String? ??
          'AI Food Scanner alerts automatically in viewfinder',
      appleHealthStatus: json['appleHealthStatus'] as String? ?? 'Connected',
      appleHealthConnected: json['appleHealthConnected'] as bool? ?? true,
      scannerHudStatus: json['scannerHudStatus'] as String? ?? 'Calibrated',
      dietaryFocus: json['dietaryFocus'] as String? ?? 'High Protein',
      mealReminders: json['mealReminders'] as bool? ?? true,
    );
  }
}

abstract class ProfileRepository {
  Future<ProfileData> getProfile();
  Future<void> setMealReminders(bool value);
}

class MockProfileRepository implements ProfileRepository {
  static const ProfileData initialSnapshot = ProfileData(
    fullName: 'Alex Johnson',
    age: 28,
    heightCm: 178,
    weightKg: '74.5',
    bmiVal: '23.5',
    bmiLabel: 'Healthy',
    goalSubtitle: 'Goal: Lose Weight (Gentle deficit)',
    targetCal: 1850,
    calibrationLabel: '100% Calibrated',
    proteinPct: 30,
    carbsPct: 45,
    fatsPct: 25,
    proteinTarget: 139,
    carbsTarget: 208,
    fatsTarget: 51,
    allergenTitle: 'Peanuts & Tree Nuts',
    allergenSubtitle: 'Strict Scan Alert Active',
    allergenBadge: 'Lethal',
    hasAllergies: true,
    scannerNote: 'AI Food Scanner alerts automatically in viewfinder',
    appleHealthStatus: 'Connected',
    appleHealthConnected: true,
    scannerHudStatus: 'Calibrated',
    dietaryFocus: 'High Protein',
    mealReminders: true,
  );

  @override
  Future<ProfileData> getProfile() async => initialSnapshot;

  @override
  Future<void> setMealReminders(bool value) async {}
}

class ApiProfileRepository implements ProfileRepository {
  final String baseUrl;
  final String? token;

  const ApiProfileRepository({required this.baseUrl, this.token});

  @override
  Future<ProfileData> getProfile() async {
    throw UnimplementedError();
  }

  @override
  Future<void> setMealReminders(bool value) async {
    throw UnimplementedError();
  }
}

class ProfileScreen extends StatefulWidget {
  final ProfileRepository? repository;

  const ProfileScreen({super.key, this.repository});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ProfileRepository _repository;
  ProfileData _data = MockProfileRepository.initialSnapshot;
  bool _reminders = MockProfileRepository.initialSnapshot.mealReminders;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? MockProfileRepository();
    _load();
  }

  Future<void> _load() async {
    final result = await _repository.getProfile();
    if (!mounted) return;
    setState(() {
      _data = result;
      _reminders = result.mealReminders;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: [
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
                      child: const Avatar(size: 80),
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
                Text(_data.fullName, style: ts(18, w: FontWeight.w800)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _metric('Age', '${_data.age}', 'yrs'),
                    _metric('Height', '${_data.heightCm}', 'cm'),
                    _metric('Weight', _data.weightKg, 'kg'),
                    _metric(
                      'BMI',
                      _data.bmiVal,
                      _data.bmiLabel,
                      green: _data.bmiLabel == 'Healthy',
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
                            _data.goalSubtitle,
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
                            '${_data.targetCal}',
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
                      _data.calibrationLabel,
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
                          flex: _data.proteinPct,
                          child: Container(color: C.green),
                        ),
                        Expanded(
                          flex: _data.carbsPct,
                          child: Container(color: C.orange),
                        ),
                        Expanded(
                          flex: _data.fatsPct,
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
                      '${_data.proteinPct}% Protein',
                      '${_data.proteinTarget}g target',
                    ),
                    _legend(
                      C.orange,
                      '${_data.carbsPct}% Carbs',
                      '${_data.carbsTarget}g target',
                    ),
                    _legend(
                      C.blue,
                      '${_data.fatsPct}% Fats',
                      '${_data.fatsTarget}g target',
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
                    color: _data.hasAllergies ? C.redTint : C.greenTint,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _data.hasAllergies
                          ? C.red.withOpacity(.2)
                          : C.green.withOpacity(.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _data.hasAllergies
                            ? LucideIcons.triangleAlert
                            : LucideIcons.shieldCheck,
                        color: _data.hasAllergies ? C.red : C.green,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _data.allergenTitle,
                              style: ts(
                                12,
                                w: FontWeight.w800,
                                color: _data.hasAllergies ? C.red : C.green,
                              ),
                            ),
                            Text(
                              _data.allergenSubtitle,
                              style: ts(
                                10,
                                color: _data.hasAllergies
                                    ? C.red.withOpacity(.8)
                                    : C.sub,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Pill(
                        _data.allergenBadge,
                        bg: _data.hasAllergies ? C.red : C.green,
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
                        _data.scannerNote,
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
                      _data.appleHealthStatus,
                      bg: _data.appleHealthConnected ? C.greenTint : C.track,
                      fg: _data.appleHealthConnected ? C.green : C.sub,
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
                    Text(_data.scannerHudStatus, style: ts(10, color: C.sub)),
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
                      Text(_data.dietaryFocus, style: ts(11, color: C.sub)),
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
                    onChanged: (v) async {
                      setState(() => _reminders = v);
                      await _repository.setMealReminders(v);
                    },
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
