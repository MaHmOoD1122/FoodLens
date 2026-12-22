import 'package:flutter/foundation.dart';

import 'models.dart';
import 'services/api_service.dart';
import 'services/local_auth_service.dart';

class UserMeal {
  final String id;
  final String title;
  final String mealType;
  final String timeLabel;

  /// Day the meal belongs to, as yyyy-MM-dd.
  final String loggedDate;
  final int grams;
  final int kcal;
  final int proteinG;
  final int carbsG;
  final int fatsG;
  final bool hasAllergyWarning;
  final String? imagePath;

  const UserMeal({
    required this.id,
    required this.title,
    required this.mealType,
    required this.timeLabel,
    this.loggedDate = '',
    required this.grams,
    required this.kcal,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatsG = 0,
    this.hasAllergyWarning = false,
    this.imagePath,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'mealType': mealType,
    'timeLabel': timeLabel,
    'loggedDate': loggedDate,
    'grams': grams,
    'kcal': kcal,
    'proteinG': proteinG,
    'carbsG': carbsG,
    'fatsG': fatsG,
    'hasAllergyWarning': hasAllergyWarning,
    'imagePath': imagePath,
  };

  factory UserMeal.fromJson(Map<String, dynamic> json) => UserMeal(
    id: json['id'] ?? '',
    title: json['title'] ?? 'Meal',
    mealType: json['mealType'] ?? 'Meal',
    timeLabel: json['timeLabel'] ?? 'Today',
    loggedDate: json['loggedDate'] ?? '',
    grams: (json['grams'] as num?)?.toInt() ?? 200,
    kcal: (json['kcal'] as num?)?.toInt() ?? 0,
    proteinG: (json['proteinG'] as num?)?.toInt() ?? 0,
    carbsG: (json['carbsG'] as num?)?.toInt() ?? 0,
    fatsG: (json['fatsG'] as num?)?.toInt() ?? 0,
    hasAllergyWarning: json['hasAllergyWarning'] ?? false,
    imagePath: json['imagePath'],
  );
}

class Patient {
  final String id;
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

  const Patient({
    required this.id,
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
  });

  factory Patient.fromJson(Map<String, dynamic> json) {
    int n(String key) => (json[key] as num?)?.round() ?? 0;
    return Patient(
      id: json['id'] ?? '',
      name: json['name'] ?? 'Patient',
      initials: json['initials'] ?? 'PT',
      age: n('age'),
      sex: json['sex'] ?? '',
      plan: json['plan'] ?? '',
      status: json['status'] ?? '',
      adh: n('adh'),
      consumed: n('consumed'),
      ceiling: n('ceiling'),
      protein: n('protein'),
      carbs: n('carbs'),
      fat: n('fat'),
      allergy: json['allergy'] == true,
      allergyTxt: json['allergyTxt'] ?? 'No allergies',
      over: json['over'] == true,
      last: json['last'] ?? 'No scan yet',
      note: json['note'] ?? '',
      gate: json['gate'] == true,
    );
  }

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
      over: newConsumed > newCeiling,
      last: last,
      note: note ?? this.note,
      gate: gate ?? this.gate,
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

  factory Protocol.fromJson(Map<String, dynamic> json) => Protocol(
    id: (json['id'] as num).toInt(),
    name: json['name'] ?? '',
    kcal: (json['kcal'] as num?)?.round() ?? 0,
    carb: (json['carb'] as num?)?.round() ?? 0,
    prot: (json['prot'] as num?)?.round() ?? 0,
    fat: (json['fat'] as num?)?.round() ?? 0,
    cat: json['cat'] ?? '',
    badge: json['badge'] ?? 'Clinical',
    desc: json['desc'] ?? '',
    assigned: (json['assigned'] as num?)?.round() ?? 0,
    allergens: List<String>.from(json['allergens'] ?? const []),
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'kcal': kcal,
    'carb': carb,
    'prot': prot,
    'fat': fat,
    'cat': cat,
    'badge': badge,
    'desc': desc,
    'allergens': allergens,
  };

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
  final String pid;
  final String type;
  final String title;
  final String time;
  final String? item;
  final String detail;
  final bool resolved;
  final String? patientName;

  const AlertItem({
    required this.id,
    required this.pid,
    required this.type,
    required this.title,
    required this.time,
    this.item,
    required this.detail,
    this.resolved = false,
    this.patientName,
  });

  factory AlertItem.fromJson(Map<String, dynamic> json) => AlertItem(
    id: json['id'] ?? '',
    pid: json['pid'] ?? '',
    type: json['type'] ?? 'allergy',
    title: json['title'] ?? '',
    time: json['time'] ?? '',
    item: json['item'],
    detail: json['detail'] ?? '',
    resolved: json['resolved'] == true,
    patientName: json['patientName'],
  );

  AlertItem copyWith({bool? resolved}) => AlertItem(
    id: id,
    pid: pid,
    type: type,
    title: title,
    time: time,
    item: item,
    detail: detail,
    resolved: resolved ?? this.resolved,
    patientName: patientName,
  );
}

String dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Averages and chart bars for a period. Averages count only logged days.
class NutritionSummary {
  const NutritionSummary({
    required this.values,
    required this.labels,
    required this.avgKcal,
    required this.avgProtein,
    required this.avgCarbs,
    required this.avgFats,
    required this.daysLogged,
    required this.warnings,
    required this.changePercent,
  });

  final List<double> values;
  final List<String> labels;
  final int avgKcal;
  final int avgProtein;
  final int avgCarbs;
  final int avgFats;
  final int daysLogged;

  /// Meals logged with an allergy warning.
  final int warnings;

  /// Change against the period before, or null when that one has no meals.
  final int? changePercent;

  String changeLabel(String period) {
    final c = changePercent;
    if (c == null) return daysLogged == 0 ? 'No meals yet' : 'New data';
    if (c == 0) return 'Same as last $period';
    return '${c < 0 ? '↓' : '↑'} ${c.abs()}% vs last $period';
  }
}

enum StatsRange { week, month, year }

/// Data shared by the patient and doctor screens. Everything comes from the
/// backend and is loaded again when another user logs in.
class AppState extends ChangeNotifier {
  AppState() {
    LocalAuthService.instance.addListener(_onAuthChanged);
    _onAuthChanged();
  }

  final ApiService _api = ApiService.instance;

  String? _userKey;
  int _session = 0;

  List<UserMeal> _meals = const [];
  bool mealsLoading = false;
  String? mealsError;

  List<Patient> _patients = const [];
  List<AlertItem> _alerts = const [];
  List<Protocol> _protocols = const [];
  bool doctorLoading = false;
  String? doctorError;

  void _onAuthChanged() {
    final user = LocalAuthService.instance.currentUser;
    final key = user == null ? null : '${user.id}/${user.approvalStatus}';
    if (key != _userKey) {
      _userKey = key;
      _session++;
      _meals = const [];
      _patients = const [];
      _alerts = const [];
      _protocols = const [];
      mealsLoading = false;
      mealsError = null;
      doctorLoading = false;
      doctorError = null;
      if (user != null && user.isUser) loadMeals();
      if (user != null && user.isApprovedDoctor) loadDoctorData();
    }
    notifyListeners();
  }

  // ───────────── Patient: meals ─────────────

  Future<void> loadMeals() async {
    final session = _session;
    mealsLoading = true;
    mealsError = null;
    notifyListeners();
    try {
      final json = await _api.get('/api/meals', query: {'date': 'all'});
      if (session != _session) return;
      _meals = [
        for (final raw in json['meals'] as List? ?? const [])
          UserMeal.fromJson(Map<String, dynamic>.from(raw as Map)),
      ];
    } catch (e) {
      if (session != _session) return;
      mealsError = apiErrorText(e);
    }
    mealsLoading = false;
    notifyListeners();
  }

  /// Pull-to-refresh: meals, and the targets a doctor may have changed.
  Future<void> refreshUserData() async {
    try {
      await LocalAuthService.instance.refreshMe();
    } catch (_) {
      // loadMeals() reports the same connection problem.
    }
    if (LocalAuthService.instance.currentUser != null) await loadMeals();
  }

  List<UserMeal> mealsOn(DateTime day) {
    final key = dateKey(day);
    return _meals.where((m) => m.loggedDate == key).toList(growable: false);
  }

  List<UserMeal> get currentUserMeals => mealsOn(DateTime.now());

  int get totalConsumedToday =>
      currentUserMeals.fold(0, (sum, m) => sum + m.kcal);

  /// Throws an [ApiException] when the meal could not be saved.
  Future<void> logMealForCurrentUser({
    required String title,
    required int kcal,
    int grams = 250,
    String mealType = 'Meal',
    int proteinG = 0,
    int carbsG = 0,
    int fatsG = 0,
    List<String> matchedAllergens = const [],
    String? imagePath,
    String? scanId,
  }) async {
    final session = _session;
    final json = await _api.post(
      '/api/meals',
      body: {
        'title': title,
        'mealType': mealType,
        'grams': grams,
        'kcal': kcal,
        'proteinG': proteinG,
        'carbsG': carbsG,
        'fatsG': fatsG,
        'hasAllergyWarning': matchedAllergens.isNotEmpty,
        'matchedAllergens': matchedAllergens,
        'imagePath': imagePath,
        'scanId': scanId,
        'loggedDate': dateKey(DateTime.now()),
      },
    );
    if (session != _session) return;
    _meals = [
      UserMeal.fromJson(Map<String, dynamic>.from(json['meal'] as Map)),
      ..._meals,
    ];
    notifyListeners();
  }

  Future<void> deleteMeal(String id) async {
    await _api.delete('/api/meals/$id');
    _meals = _meals.where((m) => m.id != id).toList();
    notifyListeners();
  }

  NutritionSummary summary(StatsRange range) {
    final now = DateTime.now();
    // Calendar arithmetic, so daylight saving changes cannot skip a day.
    DateTime daysAgo(int n) => DateTime(now.year, now.month, now.day - n);
    final length = switch (range) {
      StatsRange.week => 7,
      StatsRange.month => 28,
      StatsRange.year => 365,
    };

    List<UserMeal> between(int from, int to) {
      final first = dateKey(daysAgo(from));
      final last = dateKey(daysAgo(to));
      return _meals
          .where(
            (m) =>
                m.loggedDate.compareTo(first) >= 0 &&
                m.loggedDate.compareTo(last) <= 0,
          )
          .toList();
    }

    int daysIn(List<UserMeal> meals) =>
        meals.map((m) => m.loggedDate).toSet().length;

    double average(List<UserMeal> meals, int Function(UserMeal m) value) {
      final days = daysIn(meals);
      if (days == 0) return 0;
      return meals.fold<int>(0, (sum, m) => sum + value(m)) / days;
    }

    double avgKcal(List<UserMeal> meals) => average(meals, (m) => m.kcal);

    final values = <double>[];
    final labels = <String>[];
    switch (range) {
      case StatsRange.week:
        const names = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
        for (var i = 6; i >= 0; i--) {
          values.add(avgKcal(between(i, i)));
          labels.add(names[daysAgo(i).weekday - 1]);
        }
      case StatsRange.month:
        for (var i = 3; i >= 0; i--) {
          values.add(avgKcal(between(i * 7 + 6, i * 7)));
          labels.add('W${4 - i}');
        }
      case StatsRange.year:
        const names = ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];
        for (var i = 11; i >= 0; i--) {
          final month = DateTime(now.year, now.month - i);
          final prefix = dateKey(month).substring(0, 7);
          values.add(
            avgKcal(
              _meals.where((m) => m.loggedDate.startsWith(prefix)).toList(),
            ),
          );
          labels.add(names[month.month - 1]);
        }
    }

    final current = between(length - 1, 0);
    final before = avgKcal(between(length * 2 - 1, length));
    final avg = avgKcal(current);
    return NutritionSummary(
      values: values,
      labels: labels,
      avgKcal: avg.round(),
      avgProtein: average(current, (m) => m.proteinG).round(),
      avgCarbs: average(current, (m) => m.carbsG).round(),
      avgFats: average(current, (m) => m.fatsG).round(),
      daysLogged: daysIn(current),
      warnings: current.where((m) => m.hasAllergyWarning).length,
      changePercent: before == 0 || avg == 0
          ? null
          : ((avg - before) / before * 100).round(),
    );
  }

  // ───────────── Doctor ─────────────

  String get doctorName =>
      LocalAuthService.instance.currentUser?.fullName ?? 'Doctor';

  Future<void> loadDoctorData() async {
    final session = _session;
    doctorLoading = true;
    doctorError = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _api.get('/api/doctor/patients'),
        _api.get('/api/doctor/alerts', query: {'status': 'open'}),
        _api.get('/api/doctor/protocols'),
      ]);
      if (session != _session) return;
      List<Map<String, dynamic>> rows(int i, String key) => [
        for (final raw in results[i][key] as List? ?? const [])
          Map<String, dynamic>.from(raw as Map),
      ];
      _patients = rows(0, 'patients').map(Patient.fromJson).toList();
      _alerts = rows(1, 'alerts').map(AlertItem.fromJson).toList();
      _protocols = rows(2, 'protocols').map(Protocol.fromJson).toList();
    } catch (e) {
      if (session != _session) return;
      doctorError = apiErrorText(e);
    }
    doctorLoading = false;
    notifyListeners();
  }

  List<Patient> get patients => List.unmodifiable(_patients);

  Patient patient(String id, {String name = 'Patient'}) =>
      _patients.firstWhere(
        (p) => p.id == id,
        orElse: () => Patient(
          id: id,
          name: name,
          initials: name.isEmpty ? 'P' : name[0].toUpperCase(),
          age: 0,
          sex: '',
          plan: '',
          status: '',
          adh: 0,
          consumed: 0,
          ceiling: 2000,
          protein: 150,
          carbs: 225,
          fat: 56,
          allergy: false,
          allergyTxt: '',
          over: false,
          last: '',
          note: '',
          gate: false,
        ),
      );

  Patient alertPatient(AlertItem a) =>
      patient(a.pid, name: a.patientName ?? 'Patient');

  List<AlertItem> get openAlerts =>
      _alerts.where((a) => !a.resolved).toList(growable: false);

  Future<void> resolve(String alertId) async {
    await _api.patch('/api/doctor/alerts/$alertId/resolve');
    _alerts = _alerts.where((a) => a.id != alertId).toList();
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
    final json = await _api.put(
      '/api/doctor/patients/$patientId/targets',
      body: {
        'ceiling': ceiling,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'note': note,
        'gate': gate,
      },
    );
    final updated = Patient.fromJson(
      Map<String, dynamic>.from(json['patient'] as Map),
    );
    _patients = [for (final p in _patients) p.id == updated.id ? updated : p];
    notifyListeners();
  }

  List<Protocol> get protocols => List.unmodifiable(_protocols);

  Future<void> addProtocol(Protocol protocol) async {
    final json = await _api.post(
      '/api/doctor/protocols',
      body: protocol.toJson(),
    );
    _protocols = [
      Protocol.fromJson(Map<String, dynamic>.from(json['protocol'] as Map)),
      ..._protocols,
    ];
    notifyListeners();
  }

  Future<void> deleteProtocol(int id) async {
    await _api.delete('/api/doctor/protocols/$id');
    _protocols = _protocols.where((p) => p.id != id).toList();
    notifyListeners();
  }

  Future<void> assign(int protocolId, String patientId) async {
    await _api.post(
      '/api/doctor/protocols/$protocolId/assign',
      body: {'patientId': patientId},
    );
    await loadDoctorData();
  }
}

final app = AppState();
