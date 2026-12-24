import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/supabase_config.dart';
import '../../models.dart';
import '../../services/local_auth_service.dart';
import '../../theme.dart';

class PlatformUsersScreen extends StatefulWidget {
  final VoidCallback? onOpenApprovals;

  const PlatformUsersScreen({super.key, this.onOpenApprovals});

  @override
  State<PlatformUsersScreen> createState() => _PlatformUsersScreenState();
}

class _PlatformUsersScreenState extends State<PlatformUsersScreen> {
  int _selectedFilter = 0;
  final TextEditingController _searchController = TextEditingController();

  bool _loading = true;
  String? _error;
  List<AppUser> _allUsers = const [];
  List<AppUser> _approvedDoctors = const [];
  int _pendingDoctorCount = 0;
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
        LocalAuthService.instance.getPatients(),
        LocalAuthService.instance.getDoctorsByApproval('approved'),
        LocalAuthService.instance.getDoctorsByApproval('pending'),
      ]);
      if (!mounted) return;
      setState(() {
        _allUsers = results[0];
        _approvedDoctors = results[1];
        _pendingDoctorCount = results[2].length;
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

  Future<void> _toggleSuspend(AppUser user) async {
    if (_busyIds.contains(user.id)) return;
    final action = user.isSuspended ? 'Reinstate' : 'Suspend';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$action User?'),
        content: Text(
          user.isSuspended
              ? 'Reinstate ${user.fullName} so they can access Food Lens again?'
              : 'Suspend ${user.fullName}? They will be blocked from signing in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: user.isSuspended ? C.greenActive : C.red,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyIds.add(user.id));
    try {
      final next = await LocalAuthService.instance.toggleSuspendUser(user.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${user.fullName} status updated to $next.')),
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
      if (mounted) setState(() => _busyIds.remove(user.id));
    }
  }

  Future<void> _showLinkDoctorSheet(AppUser user) async {
    final activeDoctors =
        _approvedDoctors.where((d) => !d.isSuspended).toList();
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Link Doctor to ${user.fullName}',
                style: ts(16, w: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (activeDoctors.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'No approved active doctors available. Approve a doctor first.',
                    style: ts(13, color: C.sub),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: activeDoctors.length,
                    itemBuilder: (_, i) {
                      final doc = activeDoctors[i];
                      return ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: C.greenTint,
                          child: Icon(
                            Icons.medical_services_outlined,
                            color: C.green,
                            size: 18,
                          ),
                        ),
                        title: Text(
                          doc.fullName,
                          style: ts(13.5, w: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${doc.specialty ?? 'Clinician'} • ${doc.clinicCode ?? 'No code'}',
                          style: ts(11.5, color: C.sub),
                        ),
                        trailing: const Icon(Icons.link_rounded, color: C.green),
                        onTap: () async {
                          Navigator.pop(ctx);
                          setState(() => _busyIds.add(user.id));
                          try {
                            await LocalAuthService.instance.linkPatientToDoctor(
                              patientId: user.id,
                              doctorId: doc.id,
                            );
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Linked ${user.fullName} to ${doc.fullName}.',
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
                            if (mounted) {
                              setState(() => _busyIds.remove(user.id));
                            }
                          }
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showManageAccessSheet(AppUser user) async {
    final isLinked =
        (user.doctorName != null && user.doctorName!.isNotEmpty) ||
        (user.doctorCode != null && user.doctorCode!.isNotEmpty);
    final shortId =
        user.publicId ??
        (user.id.length > 8 ? user.id.substring(0, 8).toUpperCase() : user.id);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Manage Access',
                          style: ts(18, w: FontWeight.w700),
                        ),
                        Text(
                          '${user.fullName} • $shortId',
                          style: ts(12, color: C.sub),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: C.surfaceSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: C.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            user.email,
                            style: ts(12.5, w: FontWeight.w600),
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: user.id));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('User UUID copied'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                          child: const Icon(
                            Icons.copy_rounded,
                            size: 16,
                            color: C.green,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Role: ${user.role.toUpperCase()}  •  Status: ${user.accountStatus}',
                      style: ts(11.5, color: C.sub),
                    ),
                    if (user.isPendingDoctor) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Has a pending doctor application in Approvals.',
                        style: ts(
                          11.5,
                          w: FontWeight.w600,
                          color: C.orangeDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.link_rounded, color: C.green),
                title: Text(
                  isLinked ? 'Change Linked Doctor' : 'Link to Approved Doctor',
                  style: ts(13.5, w: FontWeight.w600),
                ),
                subtitle: Text(
                  isLinked
                      ? 'Currently linked to ${user.doctorName}'
                      : 'No active doctor link',
                  style: ts(11.5, color: C.sub),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(ctx);
                  _showLinkDoctorSheet(user);
                },
              ),
              if (isLinked)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.link_off_rounded, color: C.red),
                  title: Text(
                    'Unlink Doctor',
                    style: ts(13.5, w: FontWeight.w600, color: C.red),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    setState(() => _busyIds.add(user.id));
                    try {
                      await LocalAuthService.instance.unlinkPatientFromDoctor(
                        patientId: user.id,
                      );
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Unlinked ${user.fullName} from doctor.',
                          ),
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
                      if (mounted) setState(() => _busyIds.remove(user.id));
                    }
                  },
                ),
              if (user.isPendingDoctor)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.assignment_turned_in_outlined,
                    color: C.greenActive,
                  ),
                  title: Text(
                    'Open Clinician Approvals',
                    style: ts(13.5, w: FontWeight.w600, color: C.greenActive),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    widget.onOpenApprovals?.call();
                  },
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.admin_panel_settings_outlined,
                  color: C.blue,
                ),
                title: Text(
                  'Promote to Admin',
                  style: ts(13.5, w: FontWeight.w600),
                ),
                subtitle: Text(
                  'Grant full administrative privileges',
                  style: ts(11.5, color: C.sub),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('Promote to Admin?'),
                      content: Text(
                        'Grant full Admin permissions to ${user.fullName} (${user.email})?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dCtx, true),
                          child: const Text('Promote'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed != true || !mounted) return;
                  setState(() => _busyIds.add(user.id));
                  try {
                    await LocalAuthService.instance.setUserRole(
                      userId: user.id,
                      role: 'admin',
                    );
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('${user.fullName} promoted to Admin.'),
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
                    if (mounted) setState(() => _busyIds.remove(user.id));
                  }
                },
              ),
              const Divider(),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _toggleSuspend(user);
                  },
                  icon: Icon(
                    user.isSuspended
                        ? Icons.check_circle_outline
                        : Icons.block_rounded,
                    color: user.isSuspended ? C.green : C.red,
                  ),
                  label: Text(
                    user.isSuspended ? 'Reinstate User' : 'Suspend User',
                    style: ts(
                      13,
                      w: FontWeight.w600,
                      color: user.isSuspended ? C.green : C.red,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: user.isSuspended ? C.greenTint : C.redSoft,
                    side: BorderSide(
                      color: user.isSuspended ? C.greenBorder : C.redBorder,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final linkedCount = _allUsers
        .where(
          (u) =>
              (u.doctorName != null && u.doctorName!.isNotEmpty) ||
              (u.doctorCode != null && u.doctorCode!.isNotEmpty),
        )
        .length;
    final soloCount = _allUsers.length - linkedCount;

    final query = _searchController.text.trim().toLowerCase();
    final filtered = _allUsers.where((u) {
      final isLinked =
          (u.doctorName != null && u.doctorName!.isNotEmpty) ||
          (u.doctorCode != null && u.doctorCode!.isNotEmpty);

      final matchesChip = switch (_selectedFilter) {
        1 => isLinked,
        2 => !isLinked,
        _ => true,
      };

      final matchesQuery = query.isEmpty ||
          u.fullName.toLowerCase().contains(query) ||
          u.email.toLowerCase().contains(query) ||
          u.id.toLowerCase().contains(query) ||
          (u.publicId ?? '').toLowerCase().contains(query);

      return matchesChip && matchesQuery;
    }).toList();

    return SafeArea(
      child: _loading && _allUsers.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _allUsers.isEmpty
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
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: C.greenTint,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.verified_user_outlined,
                                  color: C.green,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Foodlens Admin',
                                style: ts(
                                  16,
                                  w: FontWeight.w700,
                                  color: C.brand,
                                ),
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
                              if (_pendingDoctorCount > 0)
                                Positioned(
                                  right: 12,
                                  top: 10,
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
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Platform Users', style: ts(22, w: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(
                        'Account status and doctor-connection oversight',
                        style: ts(13, w: FontWeight.w400, color: C.sub),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: C.greenTint,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: C.greenBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.lock_outline_rounded,
                                size: 14,
                                color: C.greenDeep,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'HIPAA Compliant • Zero PHI View',
                                style: ts(
                                  12,
                                  w: FontWeight.w600,
                                  color: C.greenDeep,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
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
                            const Icon(Icons.search, size: 20, color: C.hint),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                onChanged: (_) => setState(() {}),
                                style: ts(14),
                                decoration: InputDecoration(
                                  hintText: 'Search users...',
                                  hintStyle: ts(14, color: C.hint),
                                  border: InputBorder.none,
                                  isDense: true,
                                ),
                              ),
                            ),
                            if (_searchController.text.isNotEmpty)
                              GestureDetector(
                                onTap: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                                child: const Icon(
                                  Icons.cancel_outlined,
                                  size: 18,
                                  color: C.hint,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _UserFilterChip(
                              label: 'All',
                              count: '${_allUsers.length}',
                              isSelected: _selectedFilter == 0,
                              onTap: () => setState(() => _selectedFilter = 0),
                            ),
                            const SizedBox(width: 8),
                            _UserFilterChip(
                              label: 'Linked to Doctor',
                              count: '$linkedCount',
                              isSelected: _selectedFilter == 1,
                              onTap: () => setState(() => _selectedFilter = 1),
                            ),
                            const SizedBox(width: 8),
                            _UserFilterChip(
                              label: 'Solo Account',
                              count: '$soloCount',
                              isSelected: _selectedFilter == 2,
                              onTap: () => setState(() => _selectedFilter = 2),
                            ),
                          ],
                        ),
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
                              query.isNotEmpty
                                  ? 'No users match "$query".'
                                  : 'No users found in this filter.',
                              style: ts(13, color: C.sub),
                            ),
                          ),
                        )
                      else
                        for (int i = 0; i < filtered.length; i++) ...[
                          _PlatformUserCard(
                            user: filtered[i],
                            busy: _busyIds.contains(filtered[i].id),
                            onLinkDoctor: () =>
                                _showLinkDoctorSheet(filtered[i]),
                            onManageAccess: () =>
                                _showManageAccessSheet(filtered[i]),
                            onToggleSuspend: () => _toggleSuspend(filtered[i]),
                          ),
                          if (i != filtered.length - 1)
                            const SizedBox(height: 12),
                        ],
                    ],
                  ),
                ),
    );
  }
}

class _UserFilterChip extends StatelessWidget {
  final String label;
  final String count;
  final bool isSelected;
  final VoidCallback onTap;

  const _UserFilterChip({
    required this.label,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.22)
                    : C.surfaceSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                count,
                style: ts(
                  11,
                  w: FontWeight.w700,
                  color: isSelected ? Colors.white : C.sub,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlatformUserCard extends StatelessWidget {
  final AppUser user;
  final bool busy;
  final VoidCallback onLinkDoctor;
  final VoidCallback onManageAccess;
  final VoidCallback onToggleSuspend;

  const _PlatformUserCard({
    required this.user,
    required this.busy,
    required this.onLinkDoctor,
    required this.onManageAccess,
    required this.onToggleSuspend,
  });

  @override
  Widget build(BuildContext context) {
    final isSuspended = user.isSuspended;
    final linkedDoctor =
        (user.doctorName != null && user.doctorName!.isNotEmpty)
            ? user.doctorName
            : null;
    final shortId =
        user.publicId ??
        (user.id.length > 8 ? user.id.substring(0, 8).toUpperCase() : user.id);
    final parts = user.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final initials = parts.length >= 2
        ? '${parts.first[0]}${parts.last[0]}'.toUpperCase()
        : (parts.isNotEmpty ? parts.first[0].toUpperCase() : 'U');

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
              CircleAvatar(
                radius: 17,
                backgroundColor: C.amberTint,
                child: Text(
                  initials,
                  style: ts(12, w: FontWeight.w700, color: C.orangeDark),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.fullName,
                        style: ts(15, w: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      shortId,
                      style: ts(11, w: FontWeight.w500, color: C.hint),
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
                  color: isSuspended ? C.amberTint : C.greenTint,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSuspended ? C.amberBorder : C.greenBorder,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.circle,
                      size: 6,
                      color: isSuspended ? C.orangeDark : C.green,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isSuspended ? 'Suspended' : 'Active',
                      style: ts(
                        11,
                        w: FontWeight.w600,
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: C.surfaceSoft,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: C.cardBorder),
            ),
            child: linkedDoctor != null
                ? Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: C.greenTint,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.medical_services_outlined,
                          size: 14,
                          color: C.green,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            style: ts(12, color: C.sub),
                            children: [
                              const TextSpan(text: 'Linked to: '),
                              TextSpan(
                                text: linkedDoctor,
                                style: ts(
                                  12,
                                  w: FontWeight.w700,
                                  color: C.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Icon(Icons.check_circle, size: 18, color: C.green),
                    ],
                  )
                : Row(
                    children: [
                      const Icon(Icons.person_outline, size: 16, color: C.sub),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Independent / Solo Account',
                          style: ts(12, w: FontWeight.w500, color: C.subDark),
                        ),
                      ),
                      GestureDetector(
                        onTap: busy ? null : onLinkDoctor,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.link_rounded,
                              size: 15,
                              color: C.green,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '+ Link Doctor',
                              style: ts(12, w: FontWeight.w700, color: C.green),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 10),
          Text(
            user.isPendingDoctor
                ? '${user.email}  •  Pending Doctor Application'
                : '${user.email}  •  ${user.goalTitle}',
            style: ts(11, w: FontWeight.w400, color: C.sub),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : onManageAccess,
                  icon: const Icon(
                    Icons.manage_accounts_outlined,
                    size: 16,
                    color: C.subDark,
                  ),
                  label: Text(
                    'Manage Access',
                    style: ts(12, w: FontWeight.w600, color: C.text),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: C.card,
                    side: const BorderSide(color: C.border),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : onToggleSuspend,
                  icon: busy
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          isSuspended
                              ? Icons.check_circle_outline
                              : Icons.block_rounded,
                          size: 16,
                          color: isSuspended ? C.green : C.red,
                        ),
                  label: Text(
                    isSuspended ? 'Reinstate User' : 'Suspend User',
                    style: ts(
                      12,
                      w: FontWeight.w600,
                      color: isSuspended ? C.green : C.red,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: isSuspended ? C.greenTint : C.redSoft,
                    side: BorderSide(
                      color: isSuspended ? C.greenBorder : C.redBorder,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
