import 'package:flutter/material.dart';

import '../../services/local_auth_service.dart';
import '../../state.dart';
import '../../theme.dart';
import 'alerts_page.dart';
import 'doctor_profile_page.dart';
import 'patients_page.dart';
import 'protocols_page.dart';
import 'targets_sheet.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    app.loadDoctorData();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([app, LocalAuthService.instance]),
    builder: (_, __) {
      final n = app.openAlerts.length;
      final doc = LocalAuthService.instance.currentUser;
      return Scaffold(
        body: SafeArea(
          child: IndexedStack(
            index: tab,
            children: [
              PatientsDirectoryScreen(
                doctorName: doc?.fullName ?? 'Doctor',
                doctorRole: (doc?.specialty ?? 'CLINICAL DIETITIAN').toUpperCase(),
                inviteCode: doc?.clinicCode ?? 'PENDING',
                onTapPatientId: (id) => showTargetsSheet(context, id),
                onTapAlerts: () => setState(() => tab = 2),
              ),
              const ProtocolsPage(),
              const AlertsPage(),
              const DoctorProfilePage(),
            ],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          backgroundColor: Colors.white,
          indicatorColor: C.greenLight,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              label: 'Patients',
            ),
            const NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              label: 'Protocols',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: n > 0,
                label: Text('$n'),
                child: const Icon(Icons.notifications_none),
              ),
              label: 'Alerts',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline),
              label: 'Profile',
            ),
          ],
        ),
      );
    },
  );
}
