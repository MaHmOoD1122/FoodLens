import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

class ClinicDoctorInfo {
  final String doctorId;
  final String fullName;
  final String organization;
  final String specialty;
  final String professionalTitle;
  final String clinicCode;
  final String status;

  const ClinicDoctorInfo({
    required this.doctorId,
    required this.fullName,
    required this.organization,
    required this.specialty,
    required this.professionalTitle,
    required this.clinicCode,
    this.status = 'active',
  });

  factory ClinicDoctorInfo.fromJson(Map<String, dynamic> json) {
    return ClinicDoctorInfo(
      doctorId: json['doctor_id']?.toString() ?? '',
      fullName: (json['full_name'] as String?) ?? 'Doctor',
      organization: (json['organization'] as String?) ?? 'Verified Clinic',
      specialty: (json['specialty'] as String?) ?? 'Clinical Nutrition',
      professionalTitle:
          (json['professional_title'] as String?) ?? 'Verified Dietitian',
      clinicCode: (json['clinic_code'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'active',
    );
  }
}

class PatientSummaryRecord {
  final String userId;
  final String publicId;
  final String fullName;
  final String email;
  final int age;
  final String sex;
  final String goalTitle;
  final int targetCalories;
  final int proteinTargetG;
  final int carbsTargetG;
  final int fatsTargetG;
  final String? clinicalNote;
  final bool scannerMealGate;
  final bool noAllergies;
  final List<String> allergies;
  final bool hasHighAllergy;
  final int consumedTodayKcal;
  final String? lastMealTitle;
  final DateTime? lastMealAt;
  final bool hasCriticalAlert;
  final String? criticalAlertDetail;
  final DateTime? criticalAlertAt;

  const PatientSummaryRecord({
    required this.userId,
    required this.publicId,
    required this.fullName,
    required this.email,
    required this.age,
    required this.sex,
    required this.goalTitle,
    required this.targetCalories,
    required this.proteinTargetG,
    required this.carbsTargetG,
    required this.fatsTargetG,
    this.clinicalNote,
    this.scannerMealGate = false,
    this.noAllergies = true,
    this.allergies = const [],
    this.hasHighAllergy = false,
    this.consumedTodayKcal = 0,
    this.lastMealTitle,
    this.lastMealAt,
    this.hasCriticalAlert = false,
    this.criticalAlertDetail,
    this.criticalAlertAt,
  });

  bool get isOverCeiling => consumedTodayKcal > targetCalories && targetCalories > 0;
}

class ProtocolRecord {
  final int protocolId;
  final String doctorId;
  final String protocolName;
  final int calories;
  final num carbsPercent;
  final num proteinPercent;
  final num fatPercent;
  final String category;
  final String badge;
  final String description;
  final int assignedCount;
  final List<String> allergens;

  const ProtocolRecord({
    required this.protocolId,
    required this.doctorId,
    required this.protocolName,
    required this.calories,
    required this.carbsPercent,
    required this.proteinPercent,
    required this.fatPercent,
    this.category = 'Weight Loss',
    this.badge = 'Custom',
    this.description = '',
    this.assignedCount = 0,
    this.allergens = const [],
  });

  factory ProtocolRecord.fromJson(Map<String, dynamic> json) {
    final assignments = json['protocol_assignments'] as List? ?? const [];
    final allergenRows = json['protocol_allergens'] as List? ?? const [];
    final allergenNames = <String>[];
    for (final row in allergenRows) {
      if (row is Map) {
        final a = row['allergens'];
        final name = a is Map ? a['allergen_name'] as String? : null;
        if (name != null && name.trim().isNotEmpty) {
          allergenNames.add(name.trim());
        }
      }
    }

    final activeAssignments = assignments.where((a) {
      if (a is! Map) return false;
      final status = (a['status'] as String?) ?? 'active';
      return status == 'active';
    }).length;

    return ProtocolRecord(
      protocolId: (json['protocol_id'] as num).toInt(),
      doctorId: json['doctor_id']?.toString() ?? '',
      protocolName: (json['protocol_name'] as String?) ?? '',
      calories: (json['calories'] as num?)?.toInt() ?? 2000,
      carbsPercent: (json['carbs_percent'] as num?) ?? 45,
      proteinPercent: (json['protein_percent'] as num?) ?? 30,
      fatPercent: (json['fat_percent'] as num?) ?? 25,
      category: (json['category'] as String?) ?? 'Weight Loss',
      badge: (json['badge'] as String?) ?? 'Custom',
      description: (json['description'] as String?) ?? '',
      assignedCount: activeAssignments,
      allergens: allergenNames,
    );
  }
}

class ClinicalAlertRecord {
  final int alertId;
  final String? doctorId;
  final String patientId;
  final int? scanId;
  final String alertType;
  final String title;
  final String detail;
  final bool resolved;
  final DateTime createdAt;
  final DateTime? resolvedAt;

  const ClinicalAlertRecord({
    required this.alertId,
    this.doctorId,
    required this.patientId,
    this.scanId,
    required this.alertType,
    required this.title,
    required this.detail,
    this.resolved = false,
    required this.createdAt,
    this.resolvedAt,
  });

  factory ClinicalAlertRecord.fromJson(Map<String, dynamic> json) {
    return ClinicalAlertRecord(
      alertId: (json['alert_id'] as num).toInt(),
      doctorId: json['doctor_id']?.toString(),
      patientId: json['patient_id']?.toString() ?? '',
      scanId: (json['scan_id'] as num?)?.toInt(),
      alertType: (json['alert_type'] as String?) ?? 'general',
      title: (json['title'] as String?) ?? 'Alert',
      detail: (json['detail'] as String?) ?? '',
      resolved: (json['resolved'] as bool?) ?? false,
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '')?.toLocal() ??
              DateTime.now(),
      resolvedAt: json['resolved_at'] != null
          ? DateTime.tryParse(json['resolved_at'].toString())?.toLocal()
          : null,
    );
  }
}

class DoctorRepository {
  DoctorRepository({SupabaseClient? client})
      : _client = client ?? SupabaseConfig.client;

  final SupabaseClient _client;

  /// Looks up an approved, active doctor by clinic code via RPC.
  Future<ClinicDoctorInfo?> lookupDoctorByClinicCode(String code) async {
    final trimmed = code.trim().toUpperCase();
    if (trimmed.isEmpty) return null;

    final res = await _client.rpc(
      'lookup_doctor_by_clinic_code',
      params: {'p_code': trimmed},
    );

    if (res is List && res.isNotEmpty) {
      return ClinicDoctorInfo.fromJson(
        Map<String, dynamic>.from(res.first as Map),
      );
    }
    return null;
  }

  /// Connects the authenticated patient to an approved doctor via clinic code.
  Future<ClinicDoctorInfo> connectDoctorByClinicCode(String code) async {
    final trimmed = code.trim().toUpperCase();
    final res = await _client.rpc(
      'connect_doctor_by_clinic_code',
      params: {'p_code': trimmed},
    );

    if (res is List && res.isNotEmpty) {
      return ClinicDoctorInfo.fromJson(
        Map<String, dynamic>.from(res.first as Map),
      );
    }
    throw Exception('Unable to connect with clinic code $trimmed.');
  }

  /// Returns the currently connected active doctor for the signed-in patient.
  Future<ClinicDoctorInfo?> getMyActiveDoctor() async {
    final res = await _client.rpc('get_my_active_doctor');
    if (res is List && res.isNotEmpty) {
      return ClinicDoctorInfo.fromJson(
        Map<String, dynamic>.from(res.first as Map),
      );
    }
    return null;
  }

  /// Fetches ONLY patients actively assigned to [doctorId] (enforced by RLS).
  Future<List<PatientSummaryRecord>> getAssignedPatients(String doctorId) async {
    final links = await _client
        .from('doctor_patients')
        .select('patient_id, status, connected_at')
        .eq('doctor_id', doctorId)
        .eq('status', 'active');

    final patientIds = (links as List)
        .map((r) => (r as Map)['patient_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toList();

    if (patientIds.isEmpty) return const [];

    final usersRows = await _client
        .from('users')
        .select('user_id, public_id, full_name, email')
        .inFilter('user_id', patientIds);

    final profileRows = await _client
        .from('user_profiles')
        .select()
        .inFilter('user_id', patientIds);

    final allergyRows = await _client
        .from('user_allergies')
        .select('user_id, severity, allergens(allergen_name, high_alert)')
        .inFilter('user_id', patientIds);

    final now = DateTime.now();
    final dayStartUtc = DateTime(now.year, now.month, now.day).toUtc();

    final diaryRows = await _client
        .from('meal_diary')
        .select('user_id, title, calories, consumed_at')
        .inFilter('user_id', patientIds)
        .gte('consumed_at', dayStartUtc.toIso8601String())
        .order('consumed_at', ascending: false);

    final alertRows = await _client
        .from('alerts')
        .select('patient_id, alert_type, title, detail, created_at, resolved')
        .eq('doctor_id', doctorId)
        .eq('resolved', false)
        .inFilter('patient_id', patientIds)
        .order('created_at', ascending: false);

    final profilesById = <String, Map<String, dynamic>>{
      for (final r in (profileRows as List))
        (r as Map)['user_id'].toString(): Map<String, dynamic>.from(r),
    };

    final allergiesById = <String, List<String>>{};
    final highAlertById = <String, bool>{};
    for (final r in (allergyRows as List)) {
      final map = r as Map;
      final uid = map['user_id'].toString();
      final a = map['allergens'] as Map?;
      final name = a?['allergen_name'] as String?;
      final high = (a?['high_alert'] as bool?) ?? false;
      final sev = (map['severity'] as String?) ?? 'unknown';
      if (name != null && name.isNotEmpty) {
        allergiesById.putIfAbsent(uid, () => []).add(name);
      }
      if (high || sev == 'high' || sev == 'severe') {
        highAlertById[uid] = true;
      }
    }

    final kcalById = <String, int>{};
    final lastMealTitleById = <String, String>{};
    final lastMealAtById = <String, DateTime>{};
    for (final r in (diaryRows as List)) {
      final map = r as Map;
      final uid = map['user_id'].toString();
      final cal = (map['calories'] as num?)?.round() ?? 0;
      kcalById[uid] = (kcalById[uid] ?? 0) + cal;
      if (!lastMealTitleById.containsKey(uid)) {
        lastMealTitleById[uid] = (map['title'] as String?) ?? 'Meal';
        lastMealAtById[uid] =
            DateTime.tryParse(map['consumed_at']?.toString() ?? '')?.toLocal() ??
                now;
      }
    }

    final criticalById = <String, Map<String, dynamic>>{};
    for (final r in (alertRows as List)) {
      final map = Map<String, dynamic>.from(r as Map);
      final uid = map['patient_id'].toString();
      if (!criticalById.containsKey(uid) &&
          (map['alert_type'] == 'allergy' || map['alert_type'] == 'critical')) {
        criticalById[uid] = map;
      }
    }

    return (usersRows as List).map((raw) {
      final u = Map<String, dynamic>.from(raw as Map);
      final uid = u['user_id'].toString();
      final p = profilesById[uid] ?? const <String, dynamic>{};
      final targetCal = (p['target_calories'] as num?)?.toInt() ?? 2000;
      final proteinG = (p['protein_target_g'] as num?)?.toInt() ??
          ((targetCal * 0.30) / 4).round();
      final carbsG = (p['carbs_target_g'] as num?)?.toInt() ??
          ((targetCal * 0.45) / 4).round();
      final fatsG = (p['fats_target_g'] as num?)?.toInt() ??
          ((targetCal * 0.25) / 9).round();
      final allergies = allergiesById[uid] ?? const <String>[];
      final crit = criticalById[uid];

      return PatientSummaryRecord(
        userId: uid,
        publicId: (u['public_id'] as String?) ?? uid.substring(0, 8).toUpperCase(),
        fullName: (u['full_name'] as String?) ?? 'Patient',
        email: (u['email'] as String?) ?? '',
        age: (p['age'] as num?)?.toInt() ?? 0,
        sex: (p['sex'] as String?) ?? 'unspecified',
        goalTitle: (p['goal_title'] as String?) ?? 'Maintain weight',
        targetCalories: targetCal,
        proteinTargetG: proteinG,
        carbsTargetG: carbsG,
        fatsTargetG: fatsG,
        clinicalNote: p['clinical_note'] as String?,
        scannerMealGate: (p['scanner_meal_gate'] as bool?) ?? false,
        noAllergies: (p['no_allergies'] as bool?) ?? allergies.isEmpty,
        allergies: allergies,
        hasHighAllergy: highAlertById[uid] ?? false,
        consumedTodayKcal: kcalById[uid] ?? 0,
        lastMealTitle: lastMealTitleById[uid],
        lastMealAt: lastMealAtById[uid],
        hasCriticalAlert: crit != null,
        criticalAlertDetail: crit?['detail'] as String?,
        criticalAlertAt: crit != null
            ? DateTime.tryParse(crit['created_at']?.toString() ?? '')?.toLocal()
            : null,
      );
    }).toList();
  }

  Future<void> updatePatientTargets({
    required String patientId,
    required int targetCalories,
    required int proteinTargetG,
    required int carbsTargetG,
    required int fatsTargetG,
    required String clinicalNote,
    required bool scannerMealGate,
  }) async {
    await _client.rpc(
      'doctor_update_patient_targets',
      params: {
        'p_patient_id': patientId,
        'p_target_calories': targetCalories,
        'p_protein_target_g': proteinTargetG,
        'p_carbs_target_g': carbsTargetG,
        'p_fats_target_g': fatsTargetG,
        'p_clinical_note': clinicalNote,
        'p_scanner_meal_gate': scannerMealGate,
      },
    );
  }

  Future<List<ProtocolRecord>> getProtocols(String doctorId) async {
    final rows = await _client
        .from('nutrition_protocols')
        .select(
          'protocol_id, doctor_id, protocol_name, calories, carbs_percent, '
          'protein_percent, fat_percent, category, badge, description, created_at, '
          'protocol_assignments(assignment_id, status), '
          'protocol_allergens(allergen_id, allergens(allergen_name))',
        )
        .eq('doctor_id', doctorId)
        .order('created_at', ascending: false);

    return (rows as List)
        .map((r) => ProtocolRecord.fromJson(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  Future<ProtocolRecord> createProtocol({
    required String doctorId,
    required String name,
    required int calories,
    required num carbsPercent,
    required num proteinPercent,
    required num fatPercent,
    required String category,
    String badge = 'Custom',
    String description = '',
    List<int> allergenIds = const [],
  }) async {
    final row = await _client
        .from('nutrition_protocols')
        .insert({
          'doctor_id': doctorId,
          'protocol_name': name.trim(),
          'calories': calories,
          'carbs_percent': carbsPercent,
          'protein_percent': proteinPercent,
          'fat_percent': fatPercent,
          'category': category,
          'badge': badge,
          'description': description.trim(),
        })
        .select(
          'protocol_id, doctor_id, protocol_name, calories, carbs_percent, '
          'protein_percent, fat_percent, category, badge, description, created_at',
        )
        .single();

    final protocolId = (row['protocol_id'] as num).toInt();
    if (allergenIds.isNotEmpty) {
      await _client.from('protocol_allergens').upsert(
            allergenIds
                .map((id) => {'protocol_id': protocolId, 'allergen_id': id})
                .toList(),
            onConflict: 'protocol_id,allergen_id',
          );
    }

    return ProtocolRecord.fromJson({
      ...Map<String, dynamic>.from(row),
      'protocol_assignments': const [],
      'protocol_allergens': const [],
    });
  }

  Future<void> deleteProtocol(int protocolId) async {
    await _client
        .from('nutrition_protocols')
        .delete()
        .eq('protocol_id', protocolId);
  }

  Future<void> assignProtocolToPatient({
    required int protocolId,
    required String patientId,
  }) async {
    await _client.from('protocol_assignments').upsert({
      'protocol_id': protocolId,
      'patient_id': patientId,
      'status': 'active',
    }, onConflict: 'protocol_id,patient_id');
  }

  Future<List<ClinicalAlertRecord>> getDoctorAlerts(String doctorId) async {
    final rows = await _client
        .from('alerts')
        .select()
        .eq('doctor_id', doctorId)
        .eq('resolved', false)
        .order('created_at', ascending: false);

    return (rows as List)
        .map(
          (r) =>
              ClinicalAlertRecord.fromJson(Map<String, dynamic>.from(r as Map)),
        )
        .toList();
  }

  Future<void> resolveAlert(int alertId) async {
    await _client
        .from('alerts')
        .update({
          'resolved': true,
          'resolved_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('alert_id', alertId);
  }

  /// Creates an alert row owned by the authenticated patient (for active doctor).
  Future<void> createPatientAlert({
    required String patientId,
    String? doctorId,
    int? scanId,
    required String alertType,
    required String title,
    required String detail,
  }) async {
    await _client.from('alerts').insert({
      'patient_id': patientId,
      if (doctorId != null) 'doctor_id': doctorId,
      if (scanId != null) 'scan_id': scanId,
      'alert_type': alertType,
      'title': title,
      'detail': detail,
    });
  }
}
