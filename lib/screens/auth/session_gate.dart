import 'package:flutter/material.dart';

import '../../load_widgets.dart';
import '../../models.dart';
import '../../services/api_service.dart';
import '../../services/local_auth_service.dart';
import '../../theme.dart';
import 'sign_up.dart';

/// First screen: keeps the user logged in when the app is opened again.
class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late Future<AppUser?> _session = LocalAuthService.instance.restoreSession();

  void _retry() {
    setState(() {
      _session = LocalAuthService.instance.restoreSession();
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<AppUser?>(
    future: _session,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(
          backgroundColor: C.bg,
          body: Center(child: CircularProgressIndicator()),
        );
      }
      final error = snapshot.error;
      if (error != null) {
        return Scaffold(
          backgroundColor: C.bg,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ErrorBanner(message: apiErrorText(error), onRetry: _retry),
                  TextButton(
                    onPressed: () =>
                        Navigator.pushReplacementNamed(context, '/login'),
                    child: const Text('Go to login'),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      final user = snapshot.data;
      return user == null
          ? const SignUp()
          : LocalAuthService.instance.resolveRoleDestination(user);
    },
  );
}
