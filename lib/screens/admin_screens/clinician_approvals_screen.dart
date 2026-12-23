import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/supabase_config.dart';
import '../../models.dart';
import '../../services/local_auth_service.dart';
import '../../theme.dart';

class ClinicianApprovalsScreen extends StatefulWidget {
  const ClinicianApprovalsScreen({super.key});

  @override
  State<ClinicianApprovalsScreen> createState() =>
      _ClinicianApprovalsScreenState();
}

class _ClinicianApprovalsScreenState extends State<ClinicianApprovalsScreen> {
  int _selectedTab = 0;
  bool _loading = true;
  String? _error;
  bool _showSearch = false;
  String _query = '';
  final Set<String> _busyIds = {};

  List<AppUser> _pendingDocs = const [];
  List<AppUser> _approvedDocs = const [];
  List<AppUser> _rejectedDocs = const [];

  final TextEditingController _searchController = TextEditingController();

  String get _currentStatus => switch (_selectedTab) {
        1 => 'approved',
        2 => 'rejected',
        _ => 'pending',
      };

  List<AppUser> get _currentList => switch (_selectedTab) {
        1 => _approvedDocs,
        2 => _rejectedDocs,
        _ => _pendingDocs,
      };

  @override
  void initState() {
    super.initState();
    LocalAuthService.instance.addListener(_onAuthChanged);
    _loadData();
  }

  @override
  void dispose() {
    LocalAuthService.instance.removeListener(_onAuthChanged);
    _searchController.dispose();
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
        LocalAuthService.instance.getDoctorsByApproval('pending'),
        LocalAuthService.instance.getDoctorsByApproval('approved'),
        LocalAuthService.instance.getDoctorsByApproval('rejected'),
      ]);
      if (!mounted) return;
      setState(() {
        _pendingDocs = results[0];
        _approvedDocs = results[1];
        _rejectedDocs = results[2];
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

  Future<void> _approve(AppUser doctor) async {
    if (_busyIds.contains(doctor.id)) return;
    setState(() => _busyIds.add(doctor.id));
    try {
      final code = await LocalAuthService.instance.approveDoctor(doctor.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            code.isNotEmpty
                ? '${doctor.fullName} approved. Clinic code: $code'
                : '${doctor.fullName} approved.',
          ),
          backgroundColor: C.greenActive,
        ),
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

  Future<void> _reject(AppUser doctor) async {
    if (_busyIds.contains(doctor.id)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject Application?'),
        content: Text(
          'Are you sure you want to reject ${doctor.fullName}\'s clinician application?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyIds.add(doctor.id));
    try {
      await LocalAuthService.instance.rejectDoctor(doctor.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${doctor.fullName} application rejected.')),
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

  void _showDoctorDetails(AppUser doctor) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(doctor.fullName, style: ts(17, w: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailRow(label: 'Email', value: doctor.email),
            _DetailRow(
              label: 'Specialty',
              value: doctor.specialty ?? 'Clinical Nutrition',
            ),
            _DetailRow(
              label: 'Clinic / Hospital',
              value: doctor.org ?? 'Not provided',
            ),
            _DetailRow(
              label: 'License Number',
              value: doctor.licenseNumber ?? 'Not provided',
              copyable: true,
            ),
            if (doctor.clinicCode != null && doctor.clinicCode!.isNotEmpty)
              _DetailRow(
                label: 'Clinic Code',
                value: doctor.clinicCode!,
                copyable: true,
              ),
            _DetailRow(label: 'Approval Status', value: doctor.approvalStatus),
            _DetailRow(label: 'Account Status', value: doctor.accountStatus),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showPendingSummary() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Approvals Queue'),
        content: Text(
          _pendingDocs.isEmpty
              ? 'All clinician applications have been reviewed.'
              : '${_pendingDocs.length} clinician application(s) are waiting for verification.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final visibleDocs = _currentList.where((d) {
      if (q.isEmpty) return true;
      return d.fullName.toLowerCase().contains(q) ||
          d.email.toLowerCase().contains(q) ||
          (d.licenseNumber ?? '').toLowerCase().contains(q) ||
          (d.org ?? '').toLowerCase().contains(q) ||
          (d.specialty ?? '').toLowerCase().contains(q);
    }).toList();

    return SafeArea(
      child: _loading && _pendingDocs.isEmpty && _approvedDocs.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _pendingDocs.isEmpty && _approvedDocs.isEmpty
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
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'FOODLENS ADMIN',
                                  style: ts(
                                    11,
                                    w: FontWeight.w700,
                                    color: C.brand,
                                    ls: 0.8,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Clinician Approvals',
                                  style: ts(
                                    22,
                                    w: FontWeight.w700,
                                    color: C.text,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Review & verify doctor registrations',
                                  style: ts(
                                    13,
                                    w: FontWeight.w400,
                                    color: C.sub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _CircleIconButton(
                            icon: _showSearch ? Icons.close : Icons.search,
                            onTap: () {
                              setState(() {
                                _showSearch = !_showSearch;
                                if (!_showSearch) {
                                  _searchController.clear();
                                  _query = '';
                                }
                              });
                            },
                          ),
                          const SizedBox(width: 8),
                          _CircleIconButton(
                            icon: Icons.notifications_none_rounded,
                            hasDot: _pendingDocs.isNotEmpty,
                            onTap: _showPendingSummary,
                          ),
                        ],
                      ),
                      if (_showSearch) ...[
                        const SizedBox(height: 12),
                        Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: C.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: C.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.search, size: 18, color: C.hint),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  autofocus: true,
                                  onChanged: (v) => setState(() => _query = v),
                                  style: ts(13),
                                  decoration: InputDecoration(
                                    hintText:
                                        'Search name, email, clinic or license...',
                                    hintStyle: ts(13, color: C.hint),
                                    border: InputBorder.none,
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: C.lavender,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _SegmentTab(
                                label: 'Pending',
                                count: _pendingDocs.length,
                                isSelected: _selectedTab == 0,
                                onTap: () => setState(() => _selectedTab = 0),
                              ),
                            ),
                            Expanded(
                              child: _SegmentTab(
                                label: 'Approved',
                                count: _approvedDocs.length,
                                isSelected: _selectedTab == 1,
                                onTap: () => setState(() => _selectedTab = 1),
                              ),
                            ),
                            Expanded(
                              child: _SegmentTab(
                                label: 'Rejected',
                                count: _rejectedDocs.length,
                                isSelected: _selectedTab == 2,
                                onTap: () => setState(() => _selectedTab = 2),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _ApprovalStatCard(
                              title: 'Pending Requests',
                              value: '${_pendingDocs.length}',
                              valueColor: C.orangeDark,
                              subtitle: 'in queue',
                              subtitleColor: C.orangeDark,
                              footerText: 'Requires license audit',
                              dotColor: C.orangeBar,
                              badgeIcon: Icons.access_time_rounded,
                              badgeColor: C.orangeBar,
                              badgeBg: C.amberTint,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ApprovalStatCard(
                              title: 'Active Doctors',
                              value: '${_approvedDocs.length}',
                              valueColor: C.green,
                              subtitle: 'registered',
                              subtitleColor: C.green,
                              footerText: 'Syncing with clinics',
                              dotColor: C.green,
                              badgeIcon: Icons.check_circle_outline_rounded,
                              badgeColor: C.green,
                              badgeBg: C.greenTint,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Queue (${visibleDocs.length})',
                            style: ts(15, w: FontWeight.w700),
                          ),
                          TextButton.icon(
                            onPressed: () => _loadData(),
                            icon: const Icon(Icons.refresh, size: 15),
                            label: const Text('Refresh'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (visibleDocs.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: C.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: C.cardBorder),
                          ),
                          child: Center(
                            child: Text(
                              q.isNotEmpty
                                  ? 'No clinicians match "$_query".'
                                  : 'No clinicians in $_currentStatus status.',
                              style: ts(13, color: C.sub),
                            ),
                          ),
                        )
                      else
                        for (int i = 0; i < visibleDocs.length; i++) ...[
                          _ApprovalDoctorCard(
                            doctor: visibleDocs[i],
                            busy: _busyIds.contains(visibleDocs[i].id),
                            onViewDetails: () =>
                                _showDoctorDetails(visibleDocs[i]),
                            onApprove: () => _approve(visibleDocs[i]),
                            onReject: () => _reject(visibleDocs[i]),
                          ),
                          if (i != visibleDocs.length - 1)
                            const SizedBox(height: 14),
                        ],
                    ],
                  ),
                ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool copyable;

  const _DetailRow({
    required this.label,
    required this.value,
    this.copyable = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(label, style: ts(12, w: FontWeight.w600, color: C.sub)),
          ),
          Expanded(
            child: Text(value, style: ts(12.5, w: FontWeight.w600)),
          ),
          if (copyable)
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('$label copied'),
                    duration: const Duration(seconds: 1),
                  ),
                );
              },
              child: const Padding(
                padding: EdgeInsets.only(left: 6),
                child: Icon(Icons.copy_rounded, size: 14, color: C.green),
              ),
            ),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final bool hasDot;
  final VoidCallback onTap;

  const _CircleIconButton({
    required this.icon,
    this.hasDot = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: C.card,
          shape: BoxShape.circle,
          border: Border.all(color: C.cardBorder),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(icon, size: 20, color: C.text),
            if (hasDot)
              Positioned(
                top: 9,
                right: 10,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: C.orangeBar,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SegmentTab extends StatelessWidget {
  final String label;
  final int? count;
  final bool isSelected;
  final VoidCallback onTap;

  const _SegmentTab({
    required this.label,
    this.count,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? C.greenActive : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: ts(
                13,
                w: FontWeight.w600,
                color: isSelected ? Colors.white : C.subDark,
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.22)
                      : C.border,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: ts(
                    11,
                    w: FontWeight.w700,
                    color: isSelected ? Colors.white : C.text,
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

class _ApprovalStatCard extends StatelessWidget {
  final String title;
  final String value;
  final Color valueColor;
  final String subtitle;
  final Color subtitleColor;
  final String footerText;
  final Color dotColor;
  final IconData badgeIcon;
  final Color badgeColor;
  final Color badgeBg;

  const _ApprovalStatCard({
    required this.title,
    required this.value,
    required this.valueColor,
    required this.subtitle,
    required this.subtitleColor,
    required this.footerText,
    required this.dotColor,
    required this.badgeIcon,
    required this.badgeColor,
    required this.badgeBg,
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
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(12, w: FontWeight.w500, color: C.sub),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: badgeBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(badgeIcon, size: 15, color: badgeColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                maxLines: 1,
                style: ts(26, w: FontWeight.w700, color: valueColor),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(12, w: FontWeight.w600, color: subtitleColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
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
                  footerText,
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

class _ApprovalDoctorCard extends StatelessWidget {
  final AppUser doctor;
  final bool busy;
  final VoidCallback onViewDetails;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _ApprovalDoctorCard({
    required this.doctor,
    required this.busy,
    required this.onViewDetails,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final specialty = doctor.specialty ?? 'Clinical Nutrition';
    final clinic = doctor.org ?? 'Verified Clinic';
    final license = doctor.licenseNumber ?? 'LIC-PENDING';
    final isPending = doctor.approvalStatus == 'pending';
    final isRejected = doctor.approvalStatus == 'rejected';
    final isApproved = doctor.approvalStatus == 'approved';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: C.cardBorder),
      ),
      child: Column(
        children: [
          Text(doctor.fullName, style: ts(16, w: FontWeight.w700)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: C.greenTint,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.eco_outlined, size: 13, color: C.greenDeep),
                const SizedBox(width: 5),
                Text(
                  specialty,
                  style: ts(11, w: FontWeight.w600, color: C.greenDeep),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.local_hospital_outlined, size: 14, color: C.sub),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  clinic,
                  style: ts(12, w: FontWeight.w400, color: C.sub),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: C.surfaceSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: C.cardBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RichText(
                        text: TextSpan(
                          style: ts(12, color: C.sub),
                          children: [
                            const TextSpan(text: 'License: '),
                            TextSpan(
                              text: license,
                              style: ts(12, w: FontWeight.w700, color: C.text),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time,
                            size: 12,
                            color: C.hint,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Status: ${doctor.approvalStatus}',
                            style: ts(11, w: FontWeight.w400, color: C.sub),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onViewDetails,
                  icon: const Icon(
                    Icons.visibility_outlined,
                    size: 15,
                    color: C.green,
                  ),
                  label: Text(
                    'View ID',
                    style: ts(12, w: FontWeight.w600, color: C.text),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: C.card,
                    side: const BorderSide(color: C.border),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (isPending || isRejected) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: busy ? null : onApprove,
                    icon: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_circle_outline, size: 18),
                    label: Text(
                      isRejected ? 'Re-approve' : 'Approve',
                      style: ts(13, w: FontWeight.w600, color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: C.greenActive,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                if (isPending) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : onReject,
                      icon: const Icon(
                        Icons.cancel_outlined,
                        size: 18,
                        color: C.red,
                      ),
                      label: Text(
                        'Reject',
                        style: ts(13, w: FontWeight.w600, color: C.red),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: C.redSoft,
                        side: const BorderSide(color: C.redBorder),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ] else if (isApproved &&
              doctor.clinicCode != null &&
              doctor.clinicCode!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: doctor.clinicCode!),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Clinic code ${doctor.clinicCode} copied',
                          ),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.copy_rounded,
                      size: 15,
                      color: C.greenDeep,
                    ),
                    label: Text(
                      'Copy Code: ${doctor.clinicCode}',
                      style: ts(12, w: FontWeight.w700, color: C.greenDeep),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: C.greenTint,
                      side: const BorderSide(color: C.greenBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
