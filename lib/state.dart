import 'package:flutter/material.dart';

import 'repositories/doctor_repository.dart';
import 'repositories/meal_diary_repository.dart';
import 'services/local_auth_service.dart';

class UserMeal {
  final int? diaryId;
  final String id;
  final String title;
  final String mealType;
  final String timeLabel;
  final DateTime consumedAt;
  final int? grams;
  final int? kcal;
  final int? proteinG;
  final int? carbsG;
  final int? fatsG;
  final bool hasAllergyWarning;
  final String? imagePath;

  const UserMeal({
    this.diaryId,
    required this.id,
    required this.title,
    required this.mealType,
    required this.timeLabel,
    required this.consumedAt,
    this.grams,
    this.kcal,
    this.proteinG,
    this.carbsG,
    this.fatsG,
    this.hasAllergyWarning = false,
    this.imagePath,
  });

  factory UserMeal.fromDiaryRecord(MealDiaryRecord record) {
    final local = record.consumedAt.toLocal();
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final min = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    final portionSuffix =
        record.portionGrams != null ? ' · ${record.portionGrams!.round()}g' : '';

    return UserMeal(
      diaryId: record.diaryId,
      id: record.diaryId.toString(),
      title: record.title,
      mealType: record.mealType,
      timeLabel: '$hour12:$min $period$portionSuffix',
      consumedAt: local,
      grams: record.portionGrams?.round(),
      kcal: record.calories?.round(),
      proteinG: record.proteinG?.round(),
      carbsG: record.carbsG?.round(),
      fatsG: record.fatsG?.round(),
      hasAllergyWarning: record.allergyWarning,
      imagePath: record.imagePath,
    );
  }
}

class Patient {
  final String id;
  final String publicId;
  final String name;
  final String initials;
  final int age;
  final String sex;
  final String plan;
  final String status;
  final int adh;
  final int consumed;
  final int ceiling;
  final int protein;
  final int carbs;
  final int fat;
  final bool allergy;
  final String allergyTxt;
  final bool over;
  final String last;
  final String note;
  final bool gate;
  final bool hasCriticalAlert;
  final String? criticalAlertTime;
  final String? criticalAlertNote;

  const Patient({
    required this.id,
    this.publicId = '',
    required this.name,
    required this.initials,
    required this.age,
    required this.sex,
    required this.plan,
    required this.status,
    required this.adh,
    required this.consumed,
    required this.ceiling,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.allergy,
    required this.allergyTxt,
    required this.over,
    required this.last,
    required this.note,
    required this.gate,
    this.hasCriticalAlert = false,
    this.criticalAlertTime,
    this.criticalAlertNote,
  });

  Patient copyWith({
    int? ceiling,
    int? protein,
    int? carbs,
    int? fat,
    String? note,
    bool? gate,
    int? consumed,
  }) {
    final newCeiling = ceiling ?? this.ceiling;
    final newConsumed = consumed ?? this.consumed;
    return Patient(
      id: id,
      publicId: publicId,
      name: name,
      initials: initials,
      age: age,
      sex: sex,
      plan: plan,
      status: status,
      adh: adh,
      consumed: newConsumed,
      ceiling: newCeiling,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
      allergy: allergy,
      allergyTxt: allergyTxt,
      over: newConsumed > newCeiling && newCeiling > 0,
      last: last,
      note: note ?? this.note,
      gate: gate ?? this.gate,
      hasCriticalAlert: hasCriticalAlert,
      criticalAlertTime: criticalAlertTime,
      criticalAlertNote: criticalAlertNote,
    );
  }
}

class Protocol {
  final int id;
  final String name;
  final int kcal;
  final int carb;
  final int prot;
  final int fat;
  final String cat;
  final String badge;
  final String desc;
  final int assigned;
  final List<String> allergens;

  const Protocol({
    required this.id,
    required this.name,
    required this.kcal,
    required this.carb,
    required this.prot,
    required this.fat,
    required this.cat,
    required this.badge,
    required this.desc,
    this.assigned = 0,
    this.allergens = const [],
  });

  factory Protocol.fromRecord(ProtocolRecord r) => Protocol(
        id: r.protocolId,
        name: r.protocolName,
        kcal: r.calories,
        carb: r.carbsPercent.round(),
        prot: r.proteinPercent.round(),
        fat: r.fatPercent.round(),
        cat: r.category,
        badge: r.badge,
        desc: r.description,
        assigned: r.assignedCount,
        allergens: r.allergens,
      );

  Protocol copyWith({int? assigned}) => Protocol(
        id: id,
        name: name,
        kcal: kcal,
        carb: carb,
        prot: prot,
        fat: fat,
        cat: cat,
        badge: badge,
        desc: desc,
        assigned: assigned ?? this.assigned,
        allergens: allergens,
      );

  int grams(String macro) {
    return switch (macro) {
      'carb' => ((kcal * (carb / 100)) / 4).round(),
      'prot' => ((kcal * (prot / 100)) / 4).round(),
      'fat' => ((kcal * (fat / 100)) / 9).round(),
      _ => 0,
    };
  }
}

class AlertItem {
  final String id;
  final int? alertId;
  final String pid;
  final String type;
  final String title;
  final String time;
  final String? item;
  final String detail;
  final bool resolved;

  const AlertItem({
    required this.id,
    this.alertId,
    required this.pid,
    required this.type,
    required this.title,
    required this.time,
    this.item,
    required this.detail,
    this.resolved = false,
  });

  factory AlertItem.fromRecord(ClinicalAlertRecord r) {
    final t = r.createdAt;
    final hour12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final min = t.minute.toString().padLeft(2, '0');
    final period = t.hour >= 12 ? 'PM' : 'AM';
    return AlertItem(
      id: r.alertId.toString(),
      alertId: r.alertId,
      pid: r.patientId,
      type: r.alertType,
      title: r.title,
      time: '$hour12:$min $period',
      detail: r.detail,
      resolved: r.resolved,
    );
  }

  AlertItem copyWith({bool? resolved}) => AlertItem(
        id: id,
        alertId: alertId,
        pid: pid,
        type: type,
        title: title,
        time: time,
        item: item,
        detail: detail,
        resolved: resolved ?? this.resolved,
      );
}

abstract class AlertsRepository {
  Future<List<AlertItem>> fetchAlerts();
  Future<void> resolveAlert(String alertId);
}

class SupabaseAlertsRepository implements AlertsRepository {
  SupabaseAlertsRepository({DoctorRepository? doctorRepository})
      : _doctorRepository = doctorRepository ?? DoctorRepository();

  final DoctorRepository _doctorRepository;

  @override
  Future<List<AlertItem>> fetchAlerts() async {
    final doctorId = LocalAuthService.instance.currentUser?.id;
    if (doctorId == null) return const [];
    final rows = await _doctorRepository.getDoctorAlerts(doctorId);
    return rows.map(AlertItem.fromRecord).toList();
  }

  @override
  Future<void> resolveAlert(String alertId) async {
    final parsed = int.tryParse(alertId);
    if (parsed == null) return;
    await _doctorRepository.resolveAlert(parsed);
  }
}

class AppState extends ChangeNotifier {
  AppState({
    MealDiaryRepository? diaryRepository,
    DoctorRepository? doctorRepository,
  })  : _diaryRepository = diaryRepository ?? MealDiaryRepository(),
        _doctorRepository = doctorRepository ?? DoctorRepository() {
    _alertsRepository =
        SupabaseAlertsRepository(doctorRepository: _doctorRepository);
    LocalAuthService.instance.addListener(_onAuthChanged);
  }

  final MealDiaryRepository _diaryRepository;
  final DoctorRepository _doctorRepository;
  late AlertsRepository _alertsRepository;

  String? _activeUserId;
  bool isLoadingMeals = false;
  bool isLoadingDoctor = false;
  String? mealsError;
  String? doctorError;

  List<UserMeal> _allMeals = const [];
  List<Patient> _patients = const [];
  List<AlertItem> _alerts = const [];
  List<Protocol> _protocols = const [];

  String get doctorName =>
      LocalAuthService.instance.currentUser?.fullName ?? 'Doctor';

  void _onAuthChanged() {
    final user = LocalAuthService.instance.currentUser;
    if (user == null) {
      _activeUserId = null;
      _allMeals = const [];
      _patients = const [];
      _alerts = const [];
      _protocols = const [];
      mealsError = null;
      doctorError = null;
      notifyListeners();
      return;
    }

    if (_activeUserId != user.id) {
      _activeUserId = user.id;
      if (user.isUser) {
        loadCurrentUserMeals();
      } else if (user.isApprovedDoctor) {
        loadDoctorData();
      }
    }
  }

  /// All diary entries loaded from Supabase for the signed-in user.
  List<UserMeal> get allUserMeals => List.unmodifiable(_allMeals);

  List<UserMeal> mealsForDate(DateTime day) {
    return _allMeals
        .where(
          (m) =>
              m.consumedAt.year == day.year &&
              m.consumedAt.month == day.month &&
              m.consumedAt.day == day.day,
        )
        .toList();
  }

  List<UserMeal> get currentUserMeals => mealsForDate(DateTime.now());

  List<UserMeal> get yesterdayUserMeals =>
      mealsForDate(DateTime.now().subtract(const Duration(days: 1)));

  int get totalConsumedToday =>
      currentUserMeals.fold(0, (sum, m) => sum + (m.kcal ?? 0));

  int get totalProteinToday =>
      currentUserMeals.fold(0, (sum, m) => sum + (m.proteinG ?? 0));

  int get totalCarbsToday =>
      currentUserMeals.fold(0, (sum, m) => sum + (m.carbsG ?? 0));

  int get totalFatsToday =>
      currentUserMeals.fold(0, (sum, m) => sum + (m.fatsG ?? 0));

  /// No wearable/calorie-burn integration exists in the schema yet.
  int get burnedCaloriesToday => 0;

  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static List<UserMeal> filterMealsInRange(
    List<UserMeal> source,
    StatsRange range, {
    DateTime? now,
  }) {
    final today = _dayOnly(now ?? DateTime.now());
    final days = switch (range) {
      StatsRange.week => 7,
      StatsRange.month => 30,
      StatsRange.year => 365,
    };
    final start = today.subtract(Duration(days: days - 1));
    return source.where((m) {
      final d = _dayOnly(m.consumedAt);
      return !d.isBefore(start) && !d.isAfter(today);
    }).toList();
  }

  static int countLoggedDays(List<UserMeal> meals) {
    final uniqueDays = <DateTime>{};
    for (final m in meals) {
      uniqueDays.add(_dayOnly(m.consumedAt));
    }
    return uniqueDays.length;
  }

  static ({int avgCalories, int protein, int carbs, int fats, int loggedDays})
      computeRangeAverages(
    List<UserMeal> source,
    StatsRange range, {
    DateTime? now,
  }) {
    final meals = filterMealsInRange(source, range, now: now);
    final days = countLoggedDays(meals);
    if (meals.isEmpty || days == 0) {
      return (avgCalories: 0, protein: 0, carbs: 0, fats: 0, loggedDays: 0);
    }
    final kcal = meals.fold<int>(0, (sum, m) => sum + (m.kcal ?? 0));
    final p = meals.fold<int>(0, (sum, m) => sum + (m.proteinG ?? 0));
    final c = meals.fold<int>(0, (sum, m) => sum + (m.carbsG ?? 0));
    final f = meals.fold<int>(0, (sum, m) => sum + (m.fatsG ?? 0));
    return (
      avgCalories: (kcal / days).round(),
      protein: (p / days).round(),
      carbs: (c / days).round(),
      fats: (f / days).round(),
      loggedDays: days,
    );
  }

  List<UserMeal> mealsInRange(StatsRange range) =>
      filterMealsInRange(_allMeals, range);

  int loggedDaysInRange(StatsRange range) =>
      countLoggedDays(mealsInRange(range));

  double dailyAverageCaloriesForRange(StatsRange range) {
    final meals = mealsInRange(range);
    final days = countLoggedDays(meals);
    if (meals.isEmpty || days == 0) return 0;
    final total = meals.fold<int>(0, (sum, m) => sum + (m.kcal ?? 0));
    return total / days;
  }

  ({int protein, int carbs, int fats}) dailyAverageMacrosForRange(
    StatsRange range,
  ) {
    final res = computeRangeAverages(_allMeals, range);
    return (protein: res.protein, carbs: res.carbs, fats: res.fats);
  }

  String deltaLabelForRange(StatsRange range) {
    final avg = dailyAverageCaloriesForRange(range).round();
    if (avg == 0) return 'No logs yet';
    return switch (range) {
      StatsRange.week => 'Last 7 days',
      StatsRange.month => 'Last 30 days',
      StatsRange.year => 'Last 12 months',
    };
  }

  List<double> diarySeriesForRange(StatsRange range) {
    final now = DateTime.now();
    final today = _dayOnly(now);

    if (range == StatsRange.year) {
      // 12 calendar month buckets ending with current month.
      return List<double>.generate(12, (i) {
        final offset = 11 - i;
        final monthStart = DateTime(today.year, today.month - offset, 1);
        final nextMonthStart =
            DateTime(monthStart.year, monthStart.month + 1, 1);
        double total = 0;
        final activeDays = <DateTime>{};
        for (final m in _allMeals) {
          final d = _dayOnly(m.consumedAt);
          if (!d.isBefore(monthStart) && d.isBefore(nextMonthStart)) {
            total += (m.kcal ?? 0);
            activeDays.add(d);
          }
        }
        return activeDays.isEmpty ? 0 : total / activeDays.length;
      });
    }

    if (range == StatsRange.month) {
      // 4 weekly buckets ending today, averaged over active logged days
      // (prevents a single 50 kcal log from displaying as 7 kcal/day).
      return List<double>.generate(4, (i) {
        final bucketEnd = today.subtract(Duration(days: (3 - i) * 7));
        final bucketStart = bucketEnd.subtract(const Duration(days: 6));
        double total = 0;
        final activeDays = <DateTime>{};
        for (final m in _allMeals) {
          final d = _dayOnly(m.consumedAt);
          if (!d.isBefore(bucketStart) && !d.isAfter(bucketEnd)) {
            total += (m.kcal ?? 0);
            activeDays.add(d);
          }
        }
        return activeDays.isEmpty ? 0 : total / activeDays.length;
      });
    }

    // 7 days (oldest -> today)
    return List<double>.generate(7, (i) {
      final day = today.subtract(Duration(days: 6 - i));
      return mealsForDate(day)
          .fold<double>(0, (sum, m) => sum + (m.kcal ?? 0));
    });
  }

  double diaryDailyAverage({bool isMonth = false}) =>
      dailyAverageCaloriesForRange(
        isMonth ? StatsRange.month : StatsRange.week,
      );

  String diaryDeltaLabel({bool isMonth = false}) =>
      deltaLabelForRange(isMonth ? StatsRange.month : StatsRange.week);

  List<double> diarySeries({required bool isMonth}) =>
      diarySeriesForRange(isMonth ? StatsRange.month : StatsRange.week);

  Future<void> loadCurrentUserMeals() async {
    final userId = LocalAuthService.instance.currentUser?.id;
    if (userId == null) return;

    isLoadingMeals = true;
    mealsError = null;
    notifyListeners();

    try {
      final from = DateTime.now().subtract(const Duration(days: 365));
      final rows = await _diaryRepository.getEntriesForUser(
        userId: userId,
        from: from,
        limit: 1000,
      );
      _allMeals = rows.map(UserMeal.fromDiaryRecord).toList();
    } catch (e) {
      mealsError = e.toString();
    } finally {
      isLoadingMeals = false;
      notifyListeners();
    }
  }

  Future<UserMeal> logMealForCurrentUser({
    required String title,
    int? kcal,
    int? grams,
    String mealType = 'Meal',
    int? proteinG,
    int? carbsG,
    int? fatsG,
    bool hasAllergyWarning = false,
    String? imagePath,
    int? mealId,
    int? scanId,
    DateTime? consumedAt,
  }) async {
    final userId = LocalAuthService.instance.currentUser?.id;
    if (userId == null) {
      throw StateError('Please log in to save meal entries.');
    }

    final created = await _diaryRepository.createEntry(
      userId: userId,
      scanId: scanId,
      mealId: mealId,
      title: title,
      mealType: mealType,
      consumedAt: consumedAt ?? DateTime.now(),
      portionGrams: grams?.toDouble(),
      calories: kcal?.toDouble(),
      proteinG: proteinG?.toDouble(),
      carbsG: carbsG?.toDouble(),
      fatsG: fatsG?.toDouble(),
      allergyWarning: hasAllergyWarning,
      imagePath: imagePath,
    );

    final meal = UserMeal.fromDiaryRecord(created);
    _allMeals = [meal, ..._allMeals];
    notifyListeners();
    return meal;
  }

  Future<void> updateMealForCurrentUser({
    required int diaryId,
    String? title,
    String? mealType,
    DateTime? consumedAt,
    int? grams,
    int? kcal,
    int? proteinG,
    int? carbsG,
    int? fatsG,
    bool? hasAllergyWarning,
  }) async {
    final userId = LocalAuthService.instance.currentUser?.id;
    if (userId == null) return;

    final updated = await _diaryRepository.updateEntry(
      diaryId: diaryId,
      userId: userId,
      title: title,
      mealType: mealType,
      consumedAt: consumedAt,
      portionGrams: grams?.toDouble(),
      calories: kcal?.toDouble(),
      proteinG: proteinG?.toDouble(),
      carbsG: carbsG?.toDouble(),
      fatsG: fatsG?.toDouble(),
      allergyWarning: hasAllergyWarning,
    );

    final mapped = UserMeal.fromDiaryRecord(updated);
    _allMeals = _allMeals
        .map((m) => m.diaryId == diaryId ? mapped : m)
        .toList();
    notifyListeners();
  }

  Future<void> deleteMealForCurrentUser(int diaryId) async {
    final userId = LocalAuthService.instance.currentUser?.id;
    if (userId == null) return;

    await _diaryRepository.deleteEntry(diaryId: diaryId, userId: userId);
    _allMeals = _allMeals.where((m) => m.diaryId != diaryId).toList();
    notifyListeners();
  }

  // ─────────────── Doctor Portal Data ───────────────

  Future<void> loadDoctorData() async {
    final doctorId = LocalAuthService.instance.currentUser?.id;
    if (doctorId == null) return;

    isLoadingDoctor = true;
    doctorError = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _doctorRepository.getAssignedPatients(doctorId),
        _doctorRepository.getProtocols(doctorId),
        _alertsRepository.fetchAlerts(),
      ]);

      final summaries = results[0] as List<PatientSummaryRecord>;
      final protocolRecords = results[1] as List<ProtocolRecord>;
      final alertItems = results[2] as List<AlertItem>;

      _patients = summaries.map(_mapSummaryToPatient).toList();
      _protocols = protocolRecords.map(Protocol.fromRecord).toList();
      _alerts = alertItems;
    } catch (e) {
      doctorError = e.toString();
    } finally {
      isLoadingDoctor = false;
      notifyListeners();
    }
  }

  void configureAlertsRepository(AlertsRepository repository) {
    _alertsRepository = repository;
  }

  Future<void> syncAlertsFromSource() async {
    try {
      final remoteAlerts = await _alertsRepository.fetchAlerts();
      _alerts = remoteAlerts;
      notifyListeners();
    } catch (e) {
      doctorError = e.toString();
      notifyListeners();
    }
  }

  Patient _mapSummaryToPatient(PatientSummaryRecord s) {
    final parts = s.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final initials = parts.length >= 2
        ? '${parts.first[0]}${parts.last[0]}'.toUpperCase()
        : (parts.isNotEmpty ? parts.first[0].toUpperCase() : 'PT');
    final hasAllergy = !s.noAllergies && s.allergies.isNotEmpty;
    String? critTime;
    if (s.criticalAlertAt != null) {
      final t = s.criticalAlertAt!;
      final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
      final min = t.minute.toString().padLeft(2, '0');
      critTime = '$h:$min ${t.hour >= 12 ? 'PM' : 'AM'}';
    }

    return Patient(
      id: s.userId,
      publicId: s.publicId,
      name: s.fullName,
      initials: initials,
      age: s.age,
      sex: s.sex,
      plan: s.goalTitle,
      status: s.consumedTodayKcal == 0
          ? 'No logs today'
          : (s.isOverCeiling ? 'Over ceiling' : 'On track'),
      adh: s.consumedTodayKcal == 0
          ? 0
          : (s.isOverCeiling ? 75 : 95),
      consumed: s.consumedTodayKcal,
      ceiling: s.targetCalories,
      protein: s.proteinTargetG,
      carbs: s.carbsTargetG,
      fat: s.fatsTargetG,
      allergy: hasAllergy,
      allergyTxt: hasAllergy ? s.allergies.join(', ') : 'No allergies',
      over: s.isOverCeiling,
      last: s.lastMealTitle ?? 'No meal logged today',
      note: s.clinicalNote ?? '',
      gate: s.scannerMealGate,
      hasCriticalAlert: s.hasCriticalAlert,
      criticalAlertTime: critTime,
      criticalAlertNote: s.criticalAlertDetail,
    );
  }

  List<Patient> get patients => List.unmodifiable(_patients);

  Patient patient(String id) => _patients.firstWhere(
        (p) => p.id == id,
        orElse: () => Patient(
          id: id,
          publicId: id.length > 8 ? id.substring(0, 8).toUpperCase() : id,
          name: 'Patient',
          initials: 'PT',
          age: 0,
          sex: 'unspecified',
          plan: 'Maintain weight',
          status: 'No logs today',
          adh: 0,
          consumed: 0,
          ceiling: 2000,
          protein: 150,
          carbs: 225,
          fat: 56,
          allergy: false,
          allergyTxt: 'No allergies',
          over: false,
          last: 'No meal logged today',
          note: '',
          gate: false,
        ),
      );

  Patient alertPatient(String id) => patient(id);

  int get avgAdherence {
    if (_patients.isEmpty) return 0;
    final total = _patients.fold<int>(0, (s, p) => s + p.adh);
    return (total / _patients.length).round();
  }

  List<AlertItem> get openAlerts =>
      _alerts.where((a) => !a.resolved).toList(growable: false);

  bool hasCritical(String patientId) => _alerts.any(
        (a) => !a.resolved && a.pid == patientId && a.type == 'allergy',
      );

  Future<void> resolve(String alertId) async {
    await _alertsRepository.resolveAlert(alertId);
    _alerts = _alerts
        .map((a) => a.id == alertId ? a.copyWith(resolved: true) : a)
        .toList();
    notifyListeners();
  }

  Future<void> publishTargets(
    String patientId, {
    required int ceiling,
    required int protein,
    required int carbs,
    required int fat,
    required String note,
    required bool gate,
  }) async {
    await _doctorRepository.updatePatientTargets(
      patientId: patientId,
      targetCalories: ceiling,
      proteinTargetG: protein,
      carbsTargetG: carbs,
      fatsTargetG: fat,
      clinicalNote: note,
      scannerMealGate: gate,
    );

    final idx = _patients.indexWhere((p) => p.id == patientId);
    if (idx != -1) {
      _patients[idx] = _patients[idx].copyWith(
        ceiling: ceiling,
        protein: protein,
        carbs: carbs,
        fat: fat,
        note: note,
        gate: gate,
      );
      notifyListeners();
    }
  }

  List<Protocol> get protocols => List.unmodifiable(_protocols);

  Future<void> addProtocol(Protocol protocol) async {
    final doctorId = LocalAuthService.instance.currentUser?.id;
    if (doctorId == null) {
      throw StateError('Doctor session required.');
    }
    final created = await _doctorRepository.createProtocol(
      doctorId: doctorId,
      name: protocol.name,
      calories: protocol.kcal,
      carbsPercent: protocol.carb,
      proteinPercent: protocol.prot,
      fatPercent: protocol.fat,
      category: protocol.cat,
      badge: protocol.badge,
      description: protocol.desc,
    );
    _protocols = [Protocol.fromRecord(created), ..._protocols];
    notifyListeners();
  }

  Future<void> deleteProtocol(int id) async {
    await _doctorRepository.deleteProtocol(id);
    _protocols = _protocols.where((p) => p.id != id).toList();
    notifyListeners();
  }

  Future<void> assign(int protocolId, String patientId) async {
    await _doctorRepository.assignProtocolToPatient(
      protocolId: protocolId,
      patientId: patientId,
    );
    final doctorId = LocalAuthService.instance.currentUser?.id;
    if (doctorId != null) {
      final rows = await _doctorRepository.getProtocols(doctorId);
      _protocols = rows.map(Protocol.fromRecord).toList();
    }
    notifyListeners();
  }
}

enum StatsRange { week, month, year }

final app = AppState();
