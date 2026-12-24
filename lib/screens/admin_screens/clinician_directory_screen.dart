import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/supabase_config.dart';
import '../../models.dart';
import '../../services/local_auth_service.dart';
import '../../theme.dart';

class ClinicianDirectoryScreen extends StatefulWidget {
  final VoidCallback? onOpenApprovals;

  const ClinicianDirectoryScreen({super.key, this.onOpenApprovals});

  @override
  State<ClinicianDirectoryScreen> createState() =>
      _ClinicianDirectoryScreenState();
}

class _ClinicianDirectoryScreenState extends State<ClinicianDirectoryScreen> {
  int _selectedFilter = 0; // 0=All, 1=Nutrition, 2=Sports/Metabolic, 3=Active, 4=Suspended
  String _query = '';
  bool _loading = true;
  String? _error;
  List<AppUser> _approvedDocs = const [];
  Map<String, int> _patientCounts = const {};
  int _pendingCount = 0;
  final Set<String> _busyIds = {};

  @override
  void initState() {
    super.initState();
    LocalAuthService.instance.addListener(_onAuthChanged);
    _loadData();
  }

  @override
  void dispose() {
    LocalAuthService.instance.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (mounted) _loadData(silent: true);
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait([
        LocalAuthService.instance.getDoctorsByApproval('approved'),
        LocalAuthService.instance.getDoctorPatientCounts(),
        LocalAuthService.instance.getDoctorsByApproval('pending'),
      ]);
      if (!mounted) return;
      setState(() {
        _approvedDocs = results[0] as List<AppUser>;
        _patientCounts = results[1] as Map<String, int>;
        _pendingCount = (results[2] as List<AppUser>).length;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = SupabaseConfig.formatError(e);
        _loading = false;
      });
    }
  }

  Future<void> _toggleSuspend(AppUser doctor) async {
    if (_busyIds.contains(doctor.id)) return;
    final action = doctor.isSuspended ? 'Reinstate' : 'Suspend';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$action Doctor?'),
        content: Text(
          doctor.isSuspended
              ? 'Reinstate ${doctor.fullName} so they can access their clinician portal again?'
              : 'Suspend ${doctor.fullName}? They will not be able to log in until reinstated.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: doctor.isSuspended ? C.greenActive : C.red,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyIds.add(doctor.id));
    try {
      final next = await LocalAuthService.instance.toggleSuspendUser(doctor.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${doctor.fullName} status updated to $next.')),
      );
      await _loadData(silent: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(SupabaseConfig.formatError(e)),
          backgroundColor: C.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _busyIds.remove(doctor.id));
    }
  }

  Future<void> _showRegisterDoctorDialog() async {
    final emailCtrl = TextEditingController();
    final specCtrl = TextEditingController();
    final orgCtrl = TextEditingController();
    final licCtrl = TextEditingController();
    bool saving = false;
    String? formError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Promote & Approve Doctor',
                  style: ts(17, w: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Enter the email of an existing registered user account to approve them as a licensed clinician.',
                  style: ts(12, color: C.sub),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Doctor Account Email',
                    hintText: 'doctor@example.com',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: specCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Specialty',
                    hintText: 'Clinical Nutrition & Dietetics',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: orgCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Clinic / Hospital',
                    hintText: 'Metropolitan Clinical Center',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: licCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Medical License Number',
                    hintText: 'EGY-MED-2026-104',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (formError != null) ...[
                  const SizedBox(height: 8),
                  Text(formError!, style: ts(12, color: C.red)),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: C.greenActive,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed: saving
                        ? null
                        : () async {
                            final email = emailCtrl.text.trim();
                            final spec = specCtrl.text.trim();
                            final org = orgCtrl.text.trim();
                            final lic = licCtrl.text.trim();
                            if (email.isEmpty ||
                                spec.isEmpty ||
                                org.isEmpty ||
                                lic.isEmpty) {
                              setModal(
                                () => formError = 'All fields are required.',
                              );
                              return;
                            }
                            setModal(() {
                              saving = true;
                              formError = null;
                            });
                            try {
                              final code = await LocalAuthService.instance
                                  .registerDoctorByEmail(
                                    email: email,
                                    specialty: spec,
                                    organization: org,
                                    licenseNumber: lic,
                                  );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    code.isNotEmpty
                                        ? 'Doctor approved. Clinic code: $code'
                                        : 'Doctor approved.',
                                  ),
                                  backgroundColor: C.greenActive,
                                ),
                              );
                              await _loadData(silent: true);
                            } catch (e) {
                              setModal(() {
                                saving = false;
                                formError = SupabaseConfig.formatError(e);
                              });
                            }
                          },
                    child: saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Approve & Generate Clinic Code'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    emailCtrl.dispose();
    specCtrl.dispose();
    orgCtrl.dispose();
    licCtrl.dispose();
  }

  void _showFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              title: const Text('All Approved Doctors'),
              trailing: _selectedFilter == 0
                  ? const Icon(Icons.check, color: C.green)
                  : null,
              onTap: () {
                setState(() => _selectedFilter = 0);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              title: const Text('Active Only'),
              trailing: _selectedFilter == 3
                  ? const Icon(Icons.check, color: C.green)
                  : null,
              onTap: () {
                setState(() => _selectedFilter = 3);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              title: const Text('Suspended Only'),
              trailing: _selectedFilter == 4
                  ? const Icon(Icons.check, color: C.green)
                  : null,
              onTap: () {
                setState(() => _selectedFilter = 4);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final distinctClinics = _approvedDocs
        .map((d) => (d.org ?? '').trim().toLowerCase())
        .where((o) => o.isNotEmpty)
        .toSet()
        .length;

    final filtered = _approvedDocs.where((doc) {
      final q = _query.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          doc.fullName.toLowerCase().contains(q) ||
          (doc.org ?? '').toLowerCase().contains(q) ||
          (doc.clinicCode ?? '').toLowerCase().contains(q);

      final spec = (doc.specialty ?? '').toLowerCase();
      final matchesChip = switch (_selectedFilter) {
        1 => spec.contains('nutrition') || spec.contains('diet'),
        2 => spec.contains('sport') || spec.contains('metabol'),
        3 => !doc.isSuspended,
        4 => doc.isSuspended,
        _ => true,
      };
      return matchesQuery && matchesChip;
    }).toList();

    return SafeArea(
      child: _loading && _approvedDocs.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _approvedDocs.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _error!,
                          style: ts(13, color: C.red),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => _loadData(),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _loadData(),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.verified_user_outlined,
                                color: C.green,
                                size: 22,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Foodlens Admin',
                                style:
                                    ts(16, w: FontWeight.w700, color: C.brand),
                              ),
                            ],
                          ),
                          Stack(
                            children: [
                              IconButton(
                                onPressed: widget.onOpenApprovals,
                                icon: const Icon(
                                  Icons.notifications_none_rounded,
                                  color: C.text,
                                ),
                              ),
                              if (_pendingCount > 0)
                                Positioned(
                                  right: 12,
                                  top: 10,
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(
                                      color: C.red,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Clinician Directory',
                                  style: ts(20, w: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Manage approved doctors and clinic licensing',
                                  style: ts(
                                    12,
                                    w: FontWeight.w400,
                                    color: C.sub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: C.neon,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.verified_user,
                                  size: 13,
                                  color: C.greenDeep,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'HIPAA Guarded',
                                  style: ts(
                                    11,
                                    w: FontWeight.w700,
                                    color: C.greenDeep,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 44,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: C.card,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: C.border),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.search,
                                    size: 20,
                                    color: C.hint,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      onChanged: (v) =>
                                          setState(() => _query = v),
                                      style: ts(13),
                                      decoration: InputDecoration(
                                        hintText:
                                            'Search doctor, clinic or DOC code...',
                                        hintStyle: ts(13, color: C.hint),
                                        border: InputBorder.none,
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: _showFilterSheet,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: C.card,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: C.border),
                              ),
                              child: const Icon(
                                Icons.filter_list_rounded,
                                color: C.subDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FilterChipItem(
                              label: 'All',
                              badge: '${_approvedDocs.length}',
                              isSelected: _selectedFilter == 0,
                              onTap: () => setState(() => _selectedFilter = 0),
                            ),
                            const SizedBox(width: 8),
                            _FilterChipItem(
                              label: 'Clinical Nutrition',
                              isSelected: _selectedFilter == 1,
                              onTap: () => setState(() => _selectedFilter = 1),
                            ),
                            const SizedBox(width: 8),
                            _FilterChipItem(
                              label: 'Sports & Dietetics',
                              isSelected: _selectedFilter == 2,
                              onTap: () => setState(() => _selectedFilter = 2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _DirectoryStatCard(
                              title: 'Active Doctors',
                              value:
                                  '${_approvedDocs.where((d) => !d.isSuspended).length}',
                              footer: 'Across registered clinics',
                              dotColor: C.green,
                              icon: Icons.medical_services_outlined,
                              iconColor: C.green,
                              iconBg: C.greenTint,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _DirectoryStatCard(
                              title: 'Verified Clinics',
                              value: '$distinctClinics',
                              footer: 'Unique organizations',
                              dotColor: C.blue,
                              icon: Icons.domain_outlined,
                              iconColor: C.blue,
                              iconBg: C.blueTint,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (filtered.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: C.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: C.cardBorder),
                          ),
                          child: Center(
                            child: Text(
                              _query.isNotEmpty
                                  ? 'No doctors match "$_query".'
                                  : 'No approved doctors yet.',
                              style: ts(13, color: C.sub),
                            ),
                          ),
                        )
                      else
                        for (int i = 0; i < filtered.length; i++) ...[
                          _DirectoryDoctorCard(
                            doctor: filtered[i],
                            patientCount: _patientCounts[filtered[i].id] ?? 0,
                            busy: _busyIds.contains(filtered[i].id),
                            onToggleSuspend: () => _toggleSuspend(filtered[i]),
                          ),
                          if (i != filtered.length - 1)
                            const SizedBox(height: 12),
                        ],
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _showRegisterDoctorDialog,
                          icon: const Icon(
                            Icons.person_add_alt_1_outlined,
                            size: 20,
                          ),
                          label: Text(
                            '+ Register New Licensed Doctor',
                            style: ts(
                              14,
                              w: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: C.greenActive,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final String? badge;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChipItem({
    required this.label,
    this.badge,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? C.greenActive : C.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? C.greenActive : C.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: ts(
                12,
                w: FontWeight.w600,
                color: isSelected ? Colors.white : C.subDark,
              ),
            ),
            if (badge != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.25)
                      : C.surfaceSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badge!,
                  style: ts(
                    11,
                    w: FontWeight.w700,
                    color: isSelected ? Colors.white : C.sub,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DirectoryStatCard extends StatelessWidget {
  final String title;
  final String value;
  final String footer;
  final Color dotColor;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;

  const _DirectoryStatCard({
    required this.title,
    required this.value,
    required this.footer,
    required this.dotColor,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: ts(12, w: FontWeight.w500, color: C.sub)),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: iconColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(value, style: ts(24, w: FontWeight.w700)),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  footer,
                  style: ts(11, w: FontWeight.w400, color: C.sub),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DirectoryDoctorCard extends StatelessWidget {
  final AppUser doctor;
  final int patientCount;
  final bool busy;
  final VoidCallback onToggleSuspend;

  const _DirectoryDoctorCard({
    required this.doctor,
    required this.patientCount,
    required this.busy,
    required this.onToggleSuspend,
  });

  @override
  Widget build(BuildContext context) {
    final isSuspended = doctor.isSuspended;
    final docCode = doctor.clinicCode ?? 'DOC-0000';
    final specialty = doctor.specialty ?? 'Clinical Nutrition';
    final clinic = doctor.org ?? 'Verified Clinic';
    final verificationText = doctor.licenseNumber?.isNotEmpty == true
        ? 'Verified ${doctor.licenseNumber}'
        : 'Verified License';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(doctor.fullName, style: ts(15, w: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isSuspended ? C.lavender : C.greenBadge,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        specialty,
                        style: ts(
                          11,
                          w: FontWeight.w600,
                          color: isSuspended ? C.subDark : C.greenDeep,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isSuspended ? C.amberTint : C.neon,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.circle,
                      size: 7,
                      color: isSuspended ? C.orangeDark : C.greenDeep,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isSuspended ? 'Suspended' : 'Active',
                      style: ts(
                        11,
                        w: FontWeight.w700,
                        color: isSuspended ? C.orangeDark : C.greenDeep,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: C.surfaceSoft,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: C.cardBorder),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.local_hospital_outlined,
                  size: 15,
                  color: C.sub,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    clinic,
                    style: ts(12, w: FontWeight.w500, color: C.subDark),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: docCode));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Clinic code $docCode copied'),
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isSuspended ? C.card : C.greenTint,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isSuspended ? C.border : C.greenBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Code: ',
                          style: ts(11, w: FontWeight.w500, color: C.sub),
                        ),
                        Text(
                          docCode,
                          style: ts(
                            11,
                            w: FontWeight.w700,
                            color: isSuspended ? C.text : C.greenDeep,
                          ),
                        ),
                        if (!isSuspended) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.copy_rounded,
                            size: 12,
                            color: C.green,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.people_outline, size: 14, color: C.sub),
                  const SizedBox(width: 4),
                  Text(
                    '$patientCount Linked Patient${patientCount == 1 ? '' : 's'}',
                    style: ts(11, w: FontWeight.w500, color: C.sub),
                  ),
                ],
              ),
              Row(
                children: [
                  Icon(
                    isSuspended
                        ? Icons.warning_amber_rounded
                        : Icons.verified_user_outlined,
                    size: 14,
                    color: isSuspended ? C.orangeDark : C.green,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    verificationText,
                    style: ts(
                      11,
                      w: FontWeight.w600,
                      color: isSuspended ? C.orangeDark : C.subDark,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: busy ? null : onToggleSuspend,
              style: OutlinedButton.styleFrom(
                backgroundColor: isSuspended ? C.amberSurface : C.card,
                side: BorderSide(color: isSuspended ? C.amberBorder : C.border),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (isSuspended) ...[
                          const Icon(
                            Icons.assignment_turned_in_outlined,
                            size: 15,
                            color: C.amberDark,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          isSuspended
                              ? 'Reinstate / Review Audit'
                              : 'Manage Account / Suspend',
                          style: ts(
                            12,
                            w: FontWeight.w600,
                            color: isSuspended ? C.amberDark : C.text,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
