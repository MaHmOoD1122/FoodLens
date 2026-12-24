import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models.dart';

class AdminRepository {
  AdminRepository({SupabaseClient? client})
      : _client = client ?? SupabaseConfig.client;

  final SupabaseClient _client;

  Future<List<AppUser>> getDoctorsByApproval(String status) async {
    final rows = await _client
        .from('doctor_profiles')
        .select(
          'user_id, specialty, organization, license_number, '
          'approval_status, clinic_code, professional_title, '
          'users!doctor_profiles_user_id_fkey(full_name, email, role, account_status, public_id)',
        )
        .eq('approval_status', status);

    return (rows as List).map((raw) {
      final map = Map<String, dynamic>.from(raw as Map);
      final userMap = Map<String, dynamic>.from((map['users'] as Map?) ?? {});
      return AppUser.fromJson({
        'id': map['user_id']?.toString() ?? '',
        'publicId': userMap['public_id'],
        'fullName': userMap['full_name'] ?? 'Doctor',
        'email': userMap['email'] ?? '',
        'role': userMap['role'] ?? 'doctor',
        'accountStatus': userMap['account_status'] ?? 'active',
        'doctorApplicationStatus': map['approval_status'] ?? status,
        'approvalStatus': map['approval_status'] ?? status,
        'clinicCode': map['clinic_code'],
        'org': map['organization'],
        'specialty': map['specialty'],
        'professionalTitle': map['professional_title'],
        'licenseNumber': map['license_number'],
      });
    }).toList();
  }

  /// Fetches non-admin users plus any pending/approved doctor link metadata.
  Future<List<AppUser>> getPlatformUsers() async {
    final rows = await _client
        .from('users')
        .select('user_id, public_id, full_name, email, role, account_status')
        .neq('role', 'admin')
        .order('created_at', ascending: false);

    final userList = (rows as List)
        .map((raw) => Map<String, dynamic>.from(raw as Map))
        .toList();

    if (userList.isEmpty) return const [];

    // Fetch zero-PHI doctor-patient link summary if RPC exists.
    final linksByPatient = <String, Map<String, dynamic>>{};
    try {
      final linkRows = await _client.rpc('admin_get_user_doctor_links');
      if (linkRows is List) {
        for (final raw in linkRows) {
          if (raw is Map) {
            final map = Map<String, dynamic>.from(raw);
            final pid = map['patient_id']?.toString() ?? '';
            if (pid.isNotEmpty) {
              linksByPatient[pid] = map;
            }
          }
        }
      }
    } on PostgrestException {
      // Optional RPC not installed yet — continue cleanly without link metadata.
    }

    // Check doctor_profiles so pending applicants are accurately flagged.
    final doctorStatusByUser = <String, String>{};
    try {
      final docRows = await _client
          .from('doctor_profiles')
          .select('user_id, approval_status');
      for (final raw in (docRows as List)) {
        final map = raw as Map;
        doctorStatusByUser[map['user_id'].toString()] =
            (map['approval_status'] as String?) ?? 'pending';
      }
    } on PostgrestException {
      // Continue cleanly if unavailable.
    }

    return userList
        .where((map) => map['role'] == 'user')
        .map((map) {
          final uid = map['user_id']?.toString() ?? '';
          final link = linksByPatient[uid];
          final docStatus = doctorStatusByUser[uid];
          return AppUser.fromJson({
            'id': uid,
            'publicId': map['public_id'],
            'fullName': map['full_name'] ?? 'User',
            'email': map['email'] ?? '',
            'role': map['role'] ?? 'user',
            'accountStatus': map['account_status'] ?? 'active',
            'doctorApplicationStatus': docStatus,
            'approvalStatus': docStatus ?? 'approved',
            'doctorCode': link?['clinic_code'],
            'doctorName': link?['doctor_name'],
          });
        })
        .toList();
  }

  /// Fetches active linked patient count per doctor (zero-PHI).
  Future<Map<String, int>> getDoctorPatientCounts() async {
    final counts = <String, int>{};
    try {
      final rows = await _client.rpc('admin_get_doctor_patient_counts');
      if (rows is List) {
        for (final raw in rows) {
          if (raw is Map) {
            final id = raw['doctor_id']?.toString() ?? '';
            final count = (raw['patient_count'] as num?)?.toInt() ?? 0;
            if (id.isNotEmpty) counts[id] = count;
          }
        }
      }
      return counts;
    } on PostgrestException {
      // Fallback: count via admin_get_user_doctor_links if deployed.
      try {
        final links = await _client.rpc('admin_get_user_doctor_links');
        if (links is List) {
          for (final raw in links) {
            if (raw is Map) {
              final docId = raw['doctor_id']?.toString() ?? '';
              if (docId.isNotEmpty) {
                counts[docId] = (counts[docId] ?? 0) + 1;
              }
            }
          }
        }
      } on PostgrestException {
        // Ignore if neither RPC exists yet.
      }
      return counts;
    }
  }

  Future<String> approveDoctor(String doctorId) async {
    try {
      final res = await _client.rpc(
        'admin_approve_doctor',
        params: {'p_doctor_id': doctorId},
      );
      return res?.toString() ?? '';
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow;
      // Fallback using existing admin RLS policies + guard triggers.
      final existing = await _client
          .from('doctor_profiles')
          .select('clinic_code')
          .eq('user_id', doctorId)
          .maybeSingle();
      if (existing == null) {
        throw Exception('Doctor application not found in doctor_profiles.');
      }
      var code = (existing['clinic_code'] as String?)?.trim() ?? '';
      if (code.isEmpty) {
        code = 'DOC-${1000 + Random.secure().nextInt(9000)}';
      }
      final adminId = SupabaseConfig.currentUserId;
      await _client
          .from('doctor_profiles')
          .update({
            'approval_status': 'approved',
            'clinic_code': code,
            if (adminId != null) 'reviewed_by': adminId,
            'reviewed_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('user_id', doctorId);

      await _client
          .from('users')
          .update({'role': 'doctor', 'account_status': 'active'})
          .eq('user_id', doctorId);

      return code;
    }
  }

  Future<void> rejectDoctor(String doctorId) async {
    try {
      await _client.rpc(
        'admin_reject_doctor',
        params: {'p_doctor_id': doctorId},
      );
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow;
      final adminId = SupabaseConfig.currentUserId;
      await _client
          .from('doctor_profiles')
          .update({
            'approval_status': 'rejected',
            if (adminId != null) 'reviewed_by': adminId,
            'reviewed_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('user_id', doctorId);
    }
  }

  Future<String> toggleSuspendUser(String userId) async {
    try {
      final res = await _client.rpc(
        'admin_toggle_user_status',
        params: {'p_user_id': userId},
      );
      return res?.toString() ?? 'active';
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow;
      if (userId == SupabaseConfig.currentUserId) {
        throw Exception('Cannot suspend your own admin account.');
      }
      final row = await _client
          .from('users')
          .select('account_status')
          .eq('user_id', userId)
          .maybeSingle();
      if (row == null) throw Exception('User not found.');
      final next = row['account_status'] == 'suspended' ? 'active' : 'suspended';
      await _client
          .from('users')
          .update({'account_status': next})
          .eq('user_id', userId);
      return next;
    }
  }

  Future<void> linkPatientToDoctor({
    required String patientId,
    required String doctorId,
  }) async {
    try {
      await _client.rpc(
        'admin_link_patient_doctor',
        params: {
          'p_patient_id': patientId,
          'p_doctor_id': doctorId,
        },
      );
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') {
        throw Exception(
          'Please run migration 20261223000001_admin_management_rpcs.sql in Supabase SQL Editor first.',
        );
      }
      rethrow;
    }
  }

  Future<void> unlinkPatientFromDoctor({
    required String patientId,
    String? doctorId,
  }) async {
    try {
      await _client.rpc(
        'admin_unlink_patient_doctor',
        params: {
          'p_patient_id': patientId,
          'p_doctor_id': doctorId,
        },
      );
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') {
        throw Exception(
          'Please run migration 20261223000001_admin_management_rpcs.sql in Supabase SQL Editor first.',
        );
      }
      rethrow;
    }
  }

  Future<String> setUserRole({
    required String userId,
    required String role,
  }) async {
    try {
      final res = await _client.rpc(
        'admin_set_user_role',
        params: {'p_user_id': userId, 'p_role': role},
      );
      return res?.toString() ?? role;
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow;
      if (userId == SupabaseConfig.currentUserId && role != 'admin') {
        throw Exception('Cannot remove admin role from your own account.');
      }
      await _client
          .from('users')
          .update({'role': role})
          .eq('user_id', userId);
      return role;
    }
  }

  Future<String> registerDoctorByEmail({
    required String email,
    required String specialty,
    required String organization,
    required String licenseNumber,
  }) async {
    try {
      final res = await _client.rpc(
        'admin_register_doctor_by_email',
        params: {
          'p_email': email.trim().toLowerCase(),
          'p_specialty': specialty.trim(),
          'p_organization': organization.trim(),
          'p_license_number': licenseNumber.trim().toUpperCase(),
        },
      );
      if (res is List && res.isNotEmpty) {
        final first = res.first as Map;
        return first['clinic_code']?.toString() ?? '';
      }
      return '';
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') {
        throw Exception(
          'Please run migration 20261223000001_admin_management_rpcs.sql in Supabase SQL Editor first.',
        );
      }
      rethrow;
    }
  }
}
