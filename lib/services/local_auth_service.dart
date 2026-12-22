import 'package:flutter/material.dart';

import '../models.dart';
import '../screens/admin_screens/admin_shell.dart';
import '../screens/doctor_screens/doctor_shell.dart';
import '../screens/user_screens/main_tabs.dart';
import 'api_service.dart';

final appNavigatorKey = GlobalKey<NavigatorState>();
final appMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Login, registration and account management, backed by the API.
class LocalAuthService extends ChangeNotifier {
  LocalAuthService._() {
    _api.onSessionEnded = _handleSessionEnded;
  }
  static final LocalAuthService instance = LocalAuthService._();

  final ApiService _api = ApiService.instance;

  AppUser? currentUser;

  // Admin lists, kept until something changes so typing in a search box does
  // not send a request for every letter.
  Future<List<AppUser>>? _doctors;
  Future<List<AppUser>>? _patients;

  AppUser _setUser(Map<String, dynamic> json) {
    final user = AppUser.fromJson(
      Map<String, dynamic>.from(json['user'] as Map),
    );
    currentUser = user;
    notifyListeners();
    return user;
  }

  Future<AppUser> _startSession(Map<String, dynamic> json) async {
    _doctors = null;
    _patients = null;
    await _api.saveToken(json['token'] as String);
    return _setUser(json);
  }

  /// Logs in again with the saved token. Returns null when there is none or
  /// it is no longer valid. Throws when the server cannot be reached.
  Future<AppUser?> restoreSession() async {
    if (!await _api.hasToken()) return null;
    try {
      return _setUser(await _api.get('/api/auth/me'));
    } on ApiException catch (e) {
      if (e.sessionEnded) return null;
      rethrow;
    }
  }

  /// Reloads the profile, for example after a doctor changed the targets.
  Future<void> refreshMe() async {
    _setUser(await _api.get('/api/auth/me'));
  }

  Future<bool> isEmailTaken(String email) async {
    final json = await _api.get(
      '/api/auth/check-email',
      query: {'email': email.trim().toLowerCase()},
      auth: false,
    );
    return json['taken'] == true;
  }

  Future<AppUser> registerUser(OnboardingData onboarding) async =>
      _startSession(
        await _api.post(
          '/api/auth/register',
          body: onboarding.toRegisterJson(),
          auth: false,
        ),
      );

  Future<AppUser> registerDoctor({
    required String fullName,
    required String email,
    required String password,
    required String specialty,
    required String org,
    required String licenseNumber,
  }) async => _startSession(
    await _api.post(
      '/api/auth/register-doctor',
      body: {
        'fullName': fullName.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'specialty': specialty.trim(),
        'org': org.trim(),
        'licenseNumber': licenseNumber.trim().toUpperCase(),
      },
      auth: false,
    ),
  );

  /// Returns null when the email or password is wrong.
  Future<AppUser?> login(String email, String password) async {
    try {
      return await _startSession(
        await _api.post(
          '/api/auth/login',
          body: {'email': email.trim().toLowerCase(), 'password': password},
          auth: false,
        ),
      );
    } on ApiException catch (e) {
      if (e.statusCode == 401) return null;
      rethrow;
    }
  }

  /// Returns null when no approved doctor has this clinic code.
  Future<Doctor?> findClinic(String code) async {
    if (code.trim().isEmpty) return null;
    try {
      final json = await _api.get(
        '/api/users/clinics/lookup',
        query: {'code': code.trim().toUpperCase()},
        auth: false,
      );
      return Doctor.fromJson(Map<String, dynamic>.from(json['doctor'] as Map));
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  // ───────────── Admin ─────────────

  Future<List<AppUser>> _fetchUsers(
    String path,
    String key, [
    Map<String, String>? query,
  ]) async {
    final json = await _api.get(path, query: query);
    return [
      for (final raw in json[key] as List? ?? const [])
        AppUser.fromJson(Map<String, dynamic>.from(raw as Map)),
    ];
  }

  Future<List<AppUser>> getDoctorsByApproval(String status) async {
    final doctors = await (_doctors ??= _fetchUsers(
      '/api/admin/doctors',
      'doctors',
      {'approvalStatus': 'all'},
    ));
    return doctors.where((u) => u.approvalStatus == status).toList();
  }

  Future<List<AppUser>> getPatients() =>
      _patients ??= _fetchUsers('/api/admin/users', 'users');

  /// Drops the cached admin lists so the screens load them again.
  Future<void> refreshAdminData() async {
    _doctors = null;
    _patients = null;
    notifyListeners();
  }

  Future<void> _adminAction(Future<Object?> Function() action) async {
    try {
      await action();
      await refreshAdminData();
    } on ApiException catch (e) {
      if (!e.sessionEnded) showMessage(e.message);
    }
  }

  Future<void> approveDoctor(String doctorId) =>
      _adminAction(() => _api.patch('/api/admin/doctors/$doctorId/approve'));

  Future<void> rejectDoctor(String doctorId) =>
      _adminAction(() => _api.patch('/api/admin/doctors/$doctorId/reject'));

  Future<void> toggleSuspendUser(String userId) => _adminAction(
    () => _api.patch('/api/admin/users/$userId/toggle-suspend'),
  );

  void showMessage(String message) {
    appMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _handleSessionEnded(String message) {
    _clearUser();
    appNavigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/login',
      (_) => false,
    );
    showMessage(message);
  }

  void _clearUser() {
    currentUser = null;
    _doctors = null;
    _patients = null;
    notifyListeners();
  }

  Widget resolveRoleDestination(AppUser user) {
    if (user.isAdmin) {
      return const AdminShell();
    }
    if (user.isDoctor) {
      if (!user.isApprovedDoctor) {
        return const _PendingDoctorScreen();
      }
      return const Shell();
    }
    return const MainTabsScreen(initialIndex: 0);
  }

  Future<void> logout() async {
    _clearUser();
    await _api.clearToken();
  }
}

class _PendingDoctorScreen extends StatelessWidget {
  const _PendingDoctorScreen();

  @override
  Widget build(BuildContext context) {
    final doctor = LocalAuthService.instance.currentUser;
    final rejected = doctor?.approvalStatus == 'rejected';
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.hourglass_top_rounded, size: 56),
              const SizedBox(height: 16),
              Text(
                rejected
                    ? 'Application Not Approved'
                    : 'License Verification Pending',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Hello ${doctor?.fullName ?? 'Doctor'}, ${rejected ? 'your clinician application was not approved. Please contact support.' : 'your clinician account is waiting for admin review.'}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: () {
                  LocalAuthService.instance.logout();
                  Navigator.pushReplacementNamed(context, '/login');
                },
                child: const Text('Back to Login'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
