import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../config/supabase_config.dart';
import '../../models.dart';
import '../../repositories/profile_repository.dart' as repo;
import '../../services/local_auth_service.dart';
import '../../theme.dart';
import '../../widgets.dart';
import '../auth/login.dart';
import 'allergies_page.dart';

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

class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository({
    this.profileRepository,
  });

  final repo.ProfileRepository? profileRepository;

  @override
  Future<ProfileData> getProfile() async {
    await LocalAuthService.instance.refreshCurrentUser();
    final user = LocalAuthService.instance.currentUser;
    if (user == null) {
      throw StateError('No authenticated user found.');
    }
    final hasAllergies = !user.noAllergies && user.allergies.isNotEmpty;
    final totalG = user.proteinTargetG * 4 +
        user.carbsTargetG * 4 +
        user.fatsTargetG * 9;
    final pPct = totalG == 0 ? 30 : ((user.proteinTargetG * 4 / totalG) * 100).round();
    final cPct = totalG == 0 ? 45 : ((user.carbsTargetG * 4 / totalG) * 100).round();
    final fPct = (100 - pPct - cPct).clamp(0, 100);

    return ProfileData(
      fullName: user.fullName,
      age: user.age,
      heightCm: user.heightCm.round(),
      weightKg: user.weightKg.toStringAsFixed(1),
      bmiVal: user.bmi.toStringAsFixed(1),
      bmiLabel: user.bmiLabel,
      goalSubtitle: 'Goal: ${user.goalTitle}',
      targetCal: user.targetCalories,
      calibrationLabel: 'Synced',
      proteinPct: pPct,
      carbsPct: cPct,
      fatsPct: fPct,
      proteinTarget: user.proteinTargetG,
      carbsTarget: user.carbsTargetG,
      fatsTarget: user.fatsTargetG,
      allergenTitle:
          hasAllergies ? user.allergies.join(' & ') : 'No Allergies Configured',
      allergenSubtitle: hasAllergies
          ? 'Strict Scan Alert Active'
          : 'No active allergy exclusions',
      allergenBadge: hasAllergies ? 'Active' : 'Clear',
      hasAllergies: hasAllergies,
      scannerNote: 'AI Food Scanner uses your saved allergy profile',
      appleHealthStatus: 'Not connected',
      appleHealthConnected: false,
      scannerHudStatus: 'Ready',
      dietaryFocus: user.goalTitle,
      mealReminders: user.mealReminders,
    );
  }

  @override
  Future<void> setMealReminders(bool value) async {
    final userId = SupabaseConfig.currentUserId;
    if (userId == null) return;
    await (profileRepository ?? repo.ProfileRepository())
        .setMealReminders(userId: userId, enabled: value);
    await LocalAuthService.instance.refreshCurrentUser();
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
  ProfileData? _data;
  bool _loading = true;
  String? _error;
  bool _reminders = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? SupabaseProfileRepository();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _repository.getProfile();
      if (!mounted) return;
      setState(() {
        _data = result;
        _reminders = result.mealReminders;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = SupabaseConfig.formatError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editTargets() async {
    final user = LocalAuthService.instance.currentUser;
    if (user == null) return;

    final result = await showDialog<_ProfileEditResult>(
      context: context,
      builder: (_) => _EditProfileTargetsDialog(user: user),
    );

    if (result == null || !mounted) return;
    try {
      final profileRepo = repo.ProfileRepository();
      if (result.fullName.isNotEmpty && result.fullName != user.fullName) {
        await profileRepo.updateFullName(
          userId: user.id,
          fullName: result.fullName,
        );
      }
      await profileRepo.upsertProfile(
        userId: user.id,
        age: result.age,
        heightCm: result.heightCm,
        weightKg: result.weightKg,
        targetCalories: result.targetCalories,
      );
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated.')),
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
  }

  Future<void> _manageAllergies() async {
    final user = LocalAuthService.instance.currentUser;
    if (user == null) return;
    final data = OnboardingData()
      ..allergies.addAll(user.allergies)
      ..noAllergies = user.noAllergies;
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AllergiesPage(data: data, editMode: true),
      ),
    );
    if (updated == true && mounted) {
      await _load();
    }
  }

  Future<void> _showDietaryFocusSheet() async {
    final user = LocalAuthService.instance.currentUser;
    if (user == null) return;
    final selected = await showModalBottomSheet<GoalOption>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Dietary Focus', style: ts(18, w: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                'Choose your primary nutrition goal',
                style: ts(12, color: C.sub),
              ),
              const SizedBox(height: 14),
              for (final goal in goals)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  title: Text(
                    goal.title,
                    style: ts(13.5, w: FontWeight.w700),
                  ),
                  subtitle: Text(
                    goal.subtitle,
                    style: ts(11.5, color: C.sub),
                  ),
                  trailing: user.goalTitle == goal.title
                      ? const Icon(LucideIcons.circleCheck, color: C.green)
                      : null,
                  onTap: () => Navigator.of(ctx).pop(goal),
                ),
            ],
          ),
        ),
      ),
    );
    if (selected == null || selected.title == user.goalTitle || !mounted) return;
    try {
      await repo.ProfileRepository().upsertProfile(
        userId: user.id,
        goalTitle: selected.title,
      );
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dietary focus updated to ${selected.title}.')),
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
  }

  Future<void> _showPrivacySheet() async {
    final user = LocalAuthService.instance.currentUser;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(LucideIcons.shieldCheck, color: C.green, size: 22),
                  const SizedBox(width: 8),
                  Text('Privacy & Data Protection',
                      style: ts(18, w: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '• Your meal diary, allergies, and body metrics are protected by Supabase Auth and PostgreSQL Row Level Security (RLS) scoped to your account.',
                style: ts(12.5, color: C.text, height: 1.45),
              ),
              const SizedBox(height: 8),
              Text(
                '• Clinician access is granted only when you explicitly connect to a verified doctor using their clinic code.',
                style: ts(12.5, color: C.text, height: 1.45),
              ),
              const SizedBox(height: 8),
              Text(
                '• Formal HIPAA compliance certification and data export/deletion requests are handled by the backend administrator.',
                style: ts(12, color: C.sub, height: 1.45),
              ),
              if (user != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: C.bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: C.cardBorder),
                  ),
                  child: Text(
                    'Signed in as: ${user.email}',
                    style: ts(12, w: FontWeight.w600, color: C.text),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _data == null) {
      return const SafeArea(
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null && _data == null) {
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, style: ts(13, color: C.red)),
                const SizedBox(height: 12),
                FilledButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
    }
    final data = _data!;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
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
                      IconButton(
                        onPressed: _editTargets,
                        icon: const Icon(
                          LucideIcons.pencil,
                          size: 18,
                          color: C.green,
                        ),
                      ),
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
                            flex: data.proteinPct.clamp(1, 100),
                            child: Container(color: C.green),
                          ),
                          Expanded(
                            flex: data.carbsPct.clamp(1, 100),
                            child: Container(color: C.orange),
                          ),
                          Expanded(
                            flex: data.fatsPct.clamp(1, 100),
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
                      GestureDetector(
                        onTap: _manageAllergies,
                        child: Text(
                          'Manage',
                          style: ts(12, w: FontWeight.w700, color: C.green),
                        ),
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
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: _showDietaryFocusSheet,
                    child: _row(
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
                  ),
                  _row(
                    LucideIcons.bell,
                    'Meal Reminders',
                    trailing: Switch(
                      value: _reminders,
                      activeThumbColor: Colors.white,
                      activeTrackColor: C.green,
                      onChanged: (v) async {
                        final prev = _reminders;
                        setState(() => _reminders = v);
                        try {
                          await _repository.setMealReminders(v);
                        } catch (e) {
                          if (!mounted) return;
                          setState(() => _reminders = prev);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(SupabaseConfig.formatError(e)),
                              backgroundColor: C.red,
                            ),
                          );
                        }
                      },
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: _showPrivacySheet,
                    child: _row(
                      LucideIcons.shield,
                      'Privacy & HIPAA Data',
                      trailing: const Icon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: C.sub,
                      ),
                    ),
                  ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      await LocalAuthService.instance.logout();
                      if (!context.mounted) return;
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

class _ProfileEditResult {
  final String fullName;
  final int age;
  final double heightCm;
  final double weightKg;
  final int targetCalories;

  const _ProfileEditResult({
    required this.fullName,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.targetCalories,
  });
}

class _EditProfileTargetsDialog extends StatefulWidget {
  final AppUser user;

  const _EditProfileTargetsDialog({required this.user});

  @override
  State<_EditProfileTargetsDialog> createState() =>
      _EditProfileTargetsDialogState();
}

class _EditProfileTargetsDialogState extends State<_EditProfileTargetsDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _heightCtrl;
  late final TextEditingController _weightCtrl;
  late final TextEditingController _calCtrl;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.user.fullName);
    _ageCtrl = TextEditingController(text: widget.user.age.toString());
    _heightCtrl =
        TextEditingController(text: widget.user.heightCm.round().toString());
    _weightCtrl = TextEditingController(
      text: widget.user.weightKg.toStringAsFixed(1),
    );
    _calCtrl =
        TextEditingController(text: widget.user.targetCalories.toString());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _calCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final age = int.tryParse(_ageCtrl.text.trim());
    final height = double.tryParse(_heightCtrl.text.trim());
    final weight = double.tryParse(_weightCtrl.text.trim());
    final cal = int.tryParse(_calCtrl.text.trim());

    if (name.isEmpty) {
      setState(() => _validationError = 'Please enter your full name.');
      return;
    }
    if (age == null || age < 1 || age > 120) {
      setState(() => _validationError = 'Enter a valid age (1–120).');
      return;
    }
    if (height == null || height < 50 || height > 260) {
      setState(() => _validationError = 'Enter a valid height in cm.');
      return;
    }
    if (weight == null || weight < 20 || weight > 350) {
      setState(() => _validationError = 'Enter a valid weight in kg.');
      return;
    }
    if (cal == null || cal < 500 || cal > 10000) {
      setState(() => _validationError = 'Enter a valid daily calorie target.');
      return;
    }

    Navigator.of(context).pop(
      _ProfileEditResult(
        fullName: name,
        age: age,
        heightCm: height,
        weightKg: weight,
        targetCalories: cal,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Profile & Targets'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _ageCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Age'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _heightCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Height (cm)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _weightCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Weight (kg)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _calCtrl,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Daily Calorie Target'),
            ),
            if (_validationError != null) ...[
              const SizedBox(height: 10),
              Text(
                _validationError!,
                style: ts(12, color: C.red, w: FontWeight.w600),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
