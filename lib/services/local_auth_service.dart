import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models.dart';
import '../repositories/admin_repository.dart';
import '../repositories/allergy_repository.dart';
import '../repositories/doctor_repository.dart';
import '../repositories/profile_repository.dart';
import '../screens/admin_screens/admin_shell.dart';
import '../screens/doctor_screens/doctor_shell.dart';
import '../screens/user_screens/main_tabs.dart';

class AuthRegistrationResult {
  final AppUser? user;
  final bool needsEmailConfirmation;
  final String? message;

  const AuthRegistrationResult({
    this.user,
    this.needsEmailConfirmation = false,
    this.message,
  });
}

class LocalAuthService extends ChangeNotifier {
  LocalAuthService._() {
    _authSub = _supabase.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedOut) {
        currentUser = null;
        isInitialized = true;
        notifyListeners();
      } else if (data.event == AuthChangeEvent.tokenRefreshed &&
          data.session?.user != null &&
          currentUser == null) {
        restoreSession();
      }
    });
  }

  static final LocalAuthService instance = LocalAuthService._();

  final SupabaseClient _supabase = SupabaseConfig.client;
  final ProfileRepository _profileRepo = ProfileRepository();
  final AllergyRepository _allergyRepo = AllergyRepository();
  final DoctorRepository _doctorRepo = DoctorRepository();
  final AdminRepository _adminRepo = AdminRepository();

  StreamSubscription<AuthState>? _authSub;
  AppUser? currentUser;
  bool isInitialized = false;

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> restoreSession() async {
    try {
      final session = _supabase.auth.currentSession;
      final authUser = session?.user;
      if (authUser == null) {
        currentUser = null;
      } else {
        currentUser = await _loadUserProfile(authUser);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('restoreSession error: $e');
      }
      currentUser = null;
    } finally {
      isInitialized = true;
      notifyListeners();
    }
  }

  Future<void> refreshCurrentUser() async {
    final authUser = _supabase.auth.currentUser;
    if (authUser == null) {
      currentUser = null;
      notifyListeners();
      return;
    }
    currentUser = await _loadUserProfile(authUser);
    notifyListeners();
  }

  Future<AppUser?> _loadUserProfile(User authUser) async {
    try {
      final userRow = await _supabase
          .from('users')
          .select('user_id, public_id, full_name, email, role, account_status')
          .eq('user_id', authUser.id)
          .maybeSingle();

      final role = (userRow?['role'] as String?) ?? 'user';

      // Always check doctor_profiles for self — pending applicants still have users.role = 'user'
      // until an admin calls admin_approve_doctor().
      Map<String, dynamic>? doctorRow;
      try {
        doctorRow = await _supabase
            .from('doctor_profiles')
            .select(
              'organization, specialty, license_number, clinic_code, '
              'professional_title, approval_status',
            )
            .eq('user_id', authUser.id)
            .maybeSingle();

        // If a doctor signed up with email confirmation enabled, their profile row
        // couldn't be inserted until first authenticated session. Submit it safely now.
        final meta = authUser.userMetadata;
        if (doctorRow == null &&
            role == 'user' &&
            meta?['doctor_application_pending'] == true) {
          final specialty = (meta?['specialty'] as String?)?.trim() ?? '';
          final org = (meta?['organization'] as String?)?.trim() ?? '';
          final license =
              (meta?['license_number'] as String?)?.trim().toUpperCase() ?? '';
          if (specialty.isNotEmpty && license.isNotEmpty) {
            doctorRow = await _supabase
                .from('doctor_profiles')
                .insert({
                  'user_id': authUser.id,
                  'organization': org,
                  'specialty': specialty,
                  'license_number': license,
                  'approval_status': 'pending',
                })
                .select(
                  'organization, specialty, license_number, clinic_code, '
                  'professional_title, approval_status',
                )
                .single();
          }
        }
      } on PostgrestException catch (e) {
        if (kDebugMode) {
          debugPrint('doctor_profiles load skipped: ${e.message}');
        }
      }

      UserProfileRecord? profile;
      try {
        profile = await _profileRepo.getProfile(authUser.id);
      } on PostgrestException catch (e) {
        if (kDebugMode) {
          debugPrint('user_profiles load skipped: ${e.message}');
        }
      }

      List<String> allergyNames = const [];
      try {
        final userAllergies = await _allergyRepo.getUserAllergies(authUser.id);
        allergyNames = userAllergies
            .map((a) => a.allergenName)
            .where((n) => n.isNotEmpty)
            .toList();
      } on PostgrestException catch (e) {
        if (kDebugMode) {
          debugPrint('user_allergies load skipped: ${e.message}');
        }
      }

      ClinicDoctorInfo? linkedDoctor;
      if (role == 'user' && doctorRow == null) {
        try {
          linkedDoctor = await _doctorRepo.getMyActiveDoctor();
        } on PostgrestException {
          // Migration RPC may not be applied yet — continue cleanly.
        }
      }

      final appStatus = doctorRow?['approval_status'] as String?;

      return AppUser.fromJson({
        'id': authUser.id,
        'publicId': userRow?['public_id'],
        'fullName': userRow?['full_name'] ??
            authUser.userMetadata?['full_name'] ??
            'User',
        'email': userRow?['email'] ?? authUser.email ?? '',
        'role': role,
        'accountStatus': userRow?['account_status'] ?? 'active',
        'doctorApplicationStatus': appStatus,
        'approvalStatus':
            appStatus ?? (role == 'doctor' ? 'pending' : 'approved'),
        'clinicCode': doctorRow?['clinic_code'],
        'org': doctorRow?['organization'],
        'specialty': doctorRow?['specialty'],
        'professionalTitle': doctorRow?['professional_title'],
        'licenseNumber': doctorRow?['license_number'],
        'allergies': allergyNames,
        'noAllergies': profile?.noAllergies ?? allergyNames.isEmpty,
        'goalTitle': profile?.goalTitle ?? 'Maintain weight',
        'activityLabel': profile?.activityLevel ?? 'Moderate',
        'calorieAdjust': profile?.calorieAdjust ?? 0,
        'sex': profile?.sex ?? 'male',
        'heightCm': profile?.heightCm ?? 175.0,
        'weightKg': profile?.weightKg ?? 70.0,
        'age': profile?.age ?? 25,
        'targetCalories': profile?.targetCalories ?? 2000,
        'proteinTargetG': profile?.proteinTargetG,
        'carbsTargetG': profile?.carbsTargetG,
        'fatsTargetG': profile?.fatsTargetG,
        'mealReminders': profile?.mealReminders ?? true,
        'clinicalNote': profile?.clinicalNote,
        'scannerMealGate': profile?.scannerMealGate ?? false,
        'doctorCode': linkedDoctor?.clinicCode,
        'doctorName': linkedDoctor?.fullName,
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to load user profile: $e');
      }
      return null;
    }
  }

  /// Registers a standard user using Supabase Auth.
  /// `private.handle_new_user()` creates `public.users` and `public.user_profiles`.
  Future<AuthRegistrationResult> registerUser(OnboardingData onboarding) async {
    final email = onboarding.email.trim().toLowerCase();
    final fullName =
        onboarding.fullName.trim().isEmpty ? 'User' : onboarding.fullName.trim();

    final res = await _supabase.auth.signUp(
      email: email,
      password: onboarding.password,
      data: {'full_name': fullName},
    );

    final authUser = res.user;
    if (authUser == null) {
      throw Exception('Sign up did not return a user.');
    }

    // Supabase returns an empty identities list when the email is already registered
    // (with email confirmations enabled) to prevent user enumeration.
    if (res.user?.identities != null && res.user!.identities!.isEmpty) {
      throw const AuthException('This email is already registered.');
    }

    if (res.session == null) {
      return const AuthRegistrationResult(
        needsEmailConfirmation: true,
        message:
            'Account created. Please verify your email before logging in to finish profile sync.',
      );
    }

    await _saveOnboardingData(authUser.id, onboarding);

    final created = await _loadUserProfile(authUser);
    currentUser = created;
    notifyListeners();
    return AuthRegistrationResult(user: created);
  }

  Future<void> _saveOnboardingData(
    String userId,
    OnboardingData onboarding,
  ) async {
    await _profileRepo.upsertProfile(
      userId: userId,
      noAllergies: onboarding.noAllergies || onboarding.allergies.isEmpty,
      goalTitle: onboarding.goal.title,
      activityLevel: onboarding.activity.label,
      calorieAdjust: onboarding.calorieAdjust,
      sex: onboarding.sex.name,
      heightCm: onboarding.heightCm,
      weightKg: onboarding.weightKg,
      age: onboarding.age,
      targetCalories: onboarding.targetCalories,
    );

    await _allergyRepo.syncUserAllergiesByNames(
      userId: userId,
      allergenNames: onboarding.allergies,
      noAllergies: onboarding.noAllergies,
    );

    final code = onboarding.doctor?.code ?? onboarding.pendingDoctorCode;
    if (code != null && code.trim().isNotEmpty) {
      try {
        await _doctorRepo.connectDoctorByClinicCode(code.trim());
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Clinic code connect skipped during onboarding: $e');
        }
      }
    }
  }

  /// Registers a clinician application. Never sends role from the client;
  /// admins promote `users.role` via `admin_approve_doctor`.
  Future<AuthRegistrationResult> registerDoctor({
    required String fullName,
    required String email,
    required String password,
    required String specialty,
    required String org,
    required String licenseNumber,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final normalizedLicense = licenseNumber.trim().toUpperCase();
    final normalizedName = fullName.trim();

    final res = await _supabase.auth.signUp(
      email: normalizedEmail,
      password: password,
      data: {
        'full_name': normalizedName,
        'doctor_application_pending': true,
        'specialty': specialty.trim(),
        'organization': org.trim(),
        'license_number': normalizedLicense,
      },
    );

    final authUser = res.user;
    if (authUser == null) {
      throw Exception('Doctor sign up did not return a user.');
    }

    if (authUser.identities != null && authUser.identities!.isEmpty) {
      throw const AuthException('This email is already registered.');
    }

    if (res.session == null) {
      return const AuthRegistrationResult(
        needsEmailConfirmation: true,
        message:
            'Account created. Please confirm your email, then log in — your clinician application will be submitted automatically for admin review.',
      );
    }

    await _supabase.from('doctor_profiles').upsert({
      'user_id': authUser.id,
      'organization': org.trim(),
      'specialty': specialty.trim(),
      'license_number': normalizedLicense,
      'approval_status': 'pending',
    }, onConflict: 'user_id');

    final created = await _loadUserProfile(authUser);
    currentUser = created;
    notifyListeners();
    return AuthRegistrationResult(user: created);
  }

  /// Signs in via Supabase Auth and loads the full user profile.
  /// Throws [AuthException] on invalid credentials / unconfirmed email.
  Future<AppUser> login(String email, String password) async {
    final res = await _supabase.auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );

    final authUser = res.user;
    if (authUser == null) {
      throw const AuthException('Invalid email or password.');
    }

    final loggedUser = await _loadUserProfile(authUser);
    if (loggedUser == null) {
      throw Exception('Could not load user profile from database.');
    }

    if (loggedUser.isSuspended) {
      await _supabase.auth.signOut();
      currentUser = null;
      notifyListeners();
      throw const AuthException('This account is currently suspended.');
    }

    currentUser = loggedUser;
    notifyListeners();
    return loggedUser;
  }

  Future<void> sendPasswordResetEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty) {
      throw const AuthException('Please enter your email address first.');
    }
    await _supabase.auth.resetPasswordForEmail(normalized);
  }

  // Admin helpers delegated to AdminRepository (enforced by private.is_admin()).
  Future<List<AppUser>> getDoctorsByApproval(String status) =>
      _adminRepo.getDoctorsByApproval(status);

  Future<List<AppUser>> getPatients() => _adminRepo.getPlatformUsers();

  Future<Map<String, int>> getDoctorPatientCounts() =>
      _adminRepo.getDoctorPatientCounts();

  Future<String> approveDoctor(String doctorId) async {
    final code = await _adminRepo.approveDoctor(doctorId);
    notifyListeners();
    return code;
  }

  Future<void> rejectDoctor(String doctorId) async {
    await _adminRepo.rejectDoctor(doctorId);
    notifyListeners();
  }

  Future<String> toggleSuspendUser(String userId) async {
    final next = await _adminRepo.toggleSuspendUser(userId);
    notifyListeners();
    return next;
  }

  Future<void> linkPatientToDoctor({
    required String patientId,
    required String doctorId,
  }) async {
    await _adminRepo.linkPatientToDoctor(
      patientId: patientId,
      doctorId: doctorId,
    );
    notifyListeners();
  }

  Future<void> unlinkPatientFromDoctor({
    required String patientId,
    String? doctorId,
  }) async {
    await _adminRepo.unlinkPatientFromDoctor(
      patientId: patientId,
      doctorId: doctorId,
    );
    notifyListeners();
  }

  Future<String> setUserRole({
    required String userId,
    required String role,
  }) async {
    final updated = await _adminRepo.setUserRole(userId: userId, role: role);
    notifyListeners();
    return updated;
  }

  Future<String> registerDoctorByEmail({
    required String email,
    required String specialty,
    required String organization,
    required String licenseNumber,
  }) async {
    final code = await _adminRepo.registerDoctorByEmail(
      email: email,
      specialty: specialty,
      organization: organization,
      licenseNumber: licenseNumber,
    );
    notifyListeners();
    return code;
  }

  Widget resolveRoleDestination(AppUser user) {
    if (user.isAdmin) {
      return const AdminShell();
    }
    if (user.isPendingDoctor || user.isRejectedDoctor) {
      return _DoctorApplicationStatusScreen(
        isRejected: user.isRejectedDoctor,
      );
    }
    if (user.isApprovedDoctor) {
      return const Shell();
    }
    return const MainTabsScreen(initialIndex: 0);
  }

  Future<void> logout() async {
    await _supabase.auth.signOut();
    currentUser = null;
    notifyListeners();
  }
}

class _DoctorApplicationStatusScreen extends StatelessWidget {
  final bool isRejected;

  const _DoctorApplicationStatusScreen({this.isRejected = false});

  @override
  Widget build(BuildContext context) {
    final doctor = LocalAuthService.instance.currentUser;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isRejected
                    ? Icons.cancel_outlined
                    : Icons.hourglass_top_rounded,
                size: 56,
              ),
              const SizedBox(height: 16),
              Text(
                isRejected
                    ? 'Application Not Approved'
                    : 'License Verification Pending',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isRejected
                    ? 'Hello ${doctor?.fullName ?? 'Doctor'}, your clinician application was rejected. Contact your administrator for details.'
                    : 'Hello ${doctor?.fullName ?? 'Doctor'}, your clinician account is waiting for admin review.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: () async {
                      await LocalAuthService.instance.refreshCurrentUser();
                    },
                    child: const Text('Refresh Status'),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: () async {
                      await LocalAuthService.instance.logout();
                      if (context.mounted) {
                        Navigator.pushReplacementNamed(context, '/login');
                      }
                    },
                    child: const Text('Back to Login'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
