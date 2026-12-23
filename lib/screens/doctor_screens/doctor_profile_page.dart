import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/local_auth_service.dart';
import '../../theme.dart';

class DoctorProfilePage extends StatelessWidget {
  const DoctorProfilePage({super.key});

  Future<void> _handleLogout(BuildContext context) async {
    await LocalAuthService.instance.logout();
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  String _buildInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'DV';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length.clamp(1, 2))
          .toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final doc = LocalAuthService.instance.currentUser;
    final fullName = doc?.fullName ?? 'Dr. David Vance, MS, RD';
    final email = doc?.email ?? 'doctor@foodlens.com';
    final specialty = doc?.specialty ?? 'Clinical Dietetics & Metabolism';
    final clinic =
        doc?.org ?? 'Metropolitan Clinical Nutrition & Allergy Center';
    final clinicCode = doc?.clinicCode ?? 'DOC-8849';
    final initials = _buildInitials(fullName);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: C.greenTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.medical_services_outlined,
                    color: C.green,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Foodlens Clinician',
                  style: ts(16.5, w: FontWeight.w800, color: C.text),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: C.greenBadge,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.verified_outlined,
                    size: 13,
                    color: C.greenDeep,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'VERIFIED',
                    style: ts(
                      10,
                      w: FontWeight.w800,
                      color: C.greenDeep,
                      ls: 0.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          'Doctor Profile',
          style: ts(24, w: FontWeight.w800, color: C.text),
        ),
        const SizedBox(height: 4),
        Text(
          'Clinician details, clinic code, and session controls',
          style: ts(12.5, color: C.sub),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: C.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: const BoxDecoration(
                      color: C.greenTint,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initials,
                      style: ts(18, w: FontWeight.w800, color: C.green),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fullName,
                          style: ts(16, w: FontWeight.w800, color: C.text),
                        ),
                        const SizedBox(height: 2),
                        Text(email, style: ts(12, color: C.sub)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: C.cardBorder),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.monitor_heart_outlined,
                      size: 16,
                      color: C.green,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Specialty',
                          style: ts(11, w: FontWeight.w600, color: C.sub),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          specialty,
                          style: ts(12.5, w: FontWeight.w600, color: C.text),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.apartment_outlined,
                      size: 16,
                      color: C.green,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Practice',
                          style: ts(11, w: FontWeight.w600, color: C.sub),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          clinic,
                          style: ts(12.5, w: FontWeight.w600, color: C.text),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: C.cardBorder),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Patient Enrollment Code',
                      style: ts(11, w: FontWeight.w600, color: C.sub),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      clinicCode,
                      style: ts(20, w: FontWeight.w900, color: C.greenDeep),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: clinicCode));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Patient enrollment code copied'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: C.greenTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.copy_outlined,
                        size: 15,
                        color: C.greenDeep,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Copy',
                        style: ts(12, w: FontWeight.w700, color: C.greenDeep),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Session',
                style: ts(11.5, w: FontWeight.w600, color: C.sub),
              ),
              Text('Active on this device', style: ts(11, color: C.sub)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: OutlinedButton.icon(
            onPressed: () => _handleLogout(context),
            icon: const Icon(Icons.logout_rounded, size: 17, color: C.red),
            label: Text(
              'Log Out',
              style: ts(13.5, w: FontWeight.w700, color: C.red),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor: C.redSoft,
              side: const BorderSide(color: C.redBorder),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
