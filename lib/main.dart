import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'models.dart';
import 'screens/admin_screens/admin_shell.dart';
import 'screens/auth/login.dart';
import 'screens/auth/sign_up.dart';
import 'screens/user_screens/allergies_page.dart';
import 'services/local_auth_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  await LocalAuthService.instance.restoreSession();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      title: 'FoodLens AI System',
      home: const _AuthGate(),
      routes: {
        '/signup': (context) => const SignUp(),
        '/login': (context) => const LoginScreen(),
        '/allergies': (context) {
          final data = ModalRoute.of(context)?.settings.arguments;
          return AllergiesPage(
            data: data is OnboardingData ? data : OnboardingData(),
          );
        },
        '/admin': (context) => const AdminShell(),
        '/admin/approvals': (context) => const AdminShell(initialIndex: 0),
        '/admin/doctors': (context) => const AdminShell(initialIndex: 1),
        '/admin/users': (context) => const AdminShell(initialIndex: 2),
      },
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalAuthService.instance,
      builder: (context, _) {
        final auth = LocalAuthService.instance;
        if (!auth.isInitialized) {
          return const Scaffold(
            backgroundColor: C.bg,
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = auth.currentUser;
        if (user == null) {
          return const SignUp();
        }
        return auth.resolveRoleDestination(user);
      },
    );
  }
}
