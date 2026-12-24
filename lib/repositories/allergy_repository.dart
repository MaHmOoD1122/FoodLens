import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

class AllergenRecord {
  final int allergenId;
  final String allergenName;
  final String note;
  final bool highAlert;

  const AllergenRecord({
    required this.allergenId,
    required this.allergenName,
    this.note = '',
    this.highAlert = false,
  });

  factory AllergenRecord.fromJson(Map<String, dynamic> json) {
    return AllergenRecord(
      allergenId: (json['allergen_id'] as num).toInt(),
      allergenName: (json['allergen_name'] as String?) ?? '',
      note: (json['note'] as String?) ?? '',
      highAlert: (json['high_alert'] as bool?) ?? false,
    );
  }
}

class UserAllergyRecord {
  final String userId;
  final int allergenId;
  final String allergenName;
  final String note;
  final bool highAlert;
  final String severity;
  final String? notes;

  const UserAllergyRecord({
    required this.userId,
    required this.allergenId,
    required this.allergenName,
    this.note = '',
    this.highAlert = false,
    this.severity = 'unknown',
    this.notes,
  });

  factory UserAllergyRecord.fromJson(Map<String, dynamic> json) {
    final allergen = json['allergens'] as Map?;
    return UserAllergyRecord(
      userId: json['user_id']?.toString() ?? '',
      allergenId: (json['allergen_id'] as num).toInt(),
      allergenName: (allergen?['allergen_name'] as String?) ?? '',
      note: (allergen?['note'] as String?) ?? '',
      highAlert: (allergen?['high_alert'] as bool?) ?? false,
      severity: (json['severity'] as String?) ?? 'unknown',
      notes: json['notes'] as String?,
    );
  }
}

class AllergyRepository {
  AllergyRepository({SupabaseClient? client})
      : _client = client ?? SupabaseConfig.client;

  final SupabaseClient _client;

  Future<List<AllergenRecord>> getAllergens() async {
    final rows = await _client
        .from('allergens')
        .select('allergen_id, allergen_name, note, high_alert')
        .order('allergen_name', ascending: true);

    return (rows as List)
        .map((r) => AllergenRecord.fromJson(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  Future<List<UserAllergyRecord>> getUserAllergies(String userId) async {
    final rows = await _client
        .from('user_allergies')
        .select(
          'user_id, allergen_id, severity, notes, '
          'allergens(allergen_name, note, high_alert)',
        )
        .eq('user_id', userId);

    return (rows as List)
        .map(
          (r) =>
              UserAllergyRecord.fromJson(Map<String, dynamic>.from(r as Map)),
        )
        .toList();
  }

  Future<void> addUserAllergy({
    required String userId,
    required int allergenId,
    String severity = 'unknown',
    String? notes,
  }) async {
    await _client.from('user_allergies').upsert({
      'user_id': userId,
      'allergen_id': allergenId,
      'severity': severity,
      if (notes != null) 'notes': notes,
    }, onConflict: 'user_id,allergen_id');

    await _client
        .from('user_profiles')
        .update({'no_allergies': false})
        .eq('user_id', userId);
  }

  Future<void> updateUserAllergy({
    required String userId,
    required int allergenId,
    String? severity,
    String? notes,
  }) async {
    final payload = <String, dynamic>{
      if (severity != null) 'severity': severity,
      if (notes != null) 'notes': notes,
    };
    if (payload.isEmpty) return;

    await _client
        .from('user_allergies')
        .update(payload)
        .eq('user_id', userId)
        .eq('allergen_id', allergenId);
  }

  Future<void> removeUserAllergy({
    required String userId,
    required int allergenId,
  }) async {
    await _client
        .from('user_allergies')
        .delete()
        .eq('user_id', userId)
        .eq('allergen_id', allergenId);
  }

  /// Replaces the user's selected allergens cleanly by allergen names or IDs.
  Future<void> syncUserAllergiesByNames({
    required String userId,
    required Set<String> allergenNames,
    required bool noAllergies,
  }) async {
    final catalog = await getAllergens();
    final idByLowerName = {
      for (final a in catalog) a.allergenName.trim().toLowerCase(): a,
    };

    final existing = await getUserAllergies(userId);
    final existingIds = existing.map((e) => e.allergenId).toSet();

    final desiredIds = <int>{};
    if (!noAllergies) {
      for (final name in allergenNames) {
        final match = idByLowerName[name.trim().toLowerCase()];
        if (match != null) {
          desiredIds.add(match.allergenId);
        }
      }
    }

    final toRemove = existingIds.difference(desiredIds);
    for (final id in toRemove) {
      await _client
          .from('user_allergies')
          .delete()
          .eq('user_id', userId)
          .eq('allergen_id', id);
    }

    final toAdd = desiredIds.difference(existingIds);
    if (toAdd.isNotEmpty) {
      final rows = toAdd.map((id) {
        final allergen = catalog.firstWhere((a) => a.allergenId == id);
        return {
          'user_id': userId,
          'allergen_id': id,
          'severity': allergen.highAlert ? 'high' : 'unknown',
        };
      }).toList();
      await _client
          .from('user_allergies')
          .upsert(rows, onConflict: 'user_id,allergen_id');
    }

    await _client
        .from('user_profiles')
        .update({'no_allergies': noAllergies || desiredIds.isEmpty})
        .eq('user_id', userId);
  }
}
