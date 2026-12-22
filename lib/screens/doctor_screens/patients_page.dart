import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../load_widgets.dart';
import '../../services/local_auth_service.dart';
import '../../state.dart';
import 'targets_sheet.dart';

class PatientItem {
  final String id;
  final String name;
  final int age;
  final String sex;
  final String initials;
  final String? avatarUrl;
  final int adherence;
  final String adherenceLabel;
  final int consumedKcal;
  final int ceilingKcal;
  final String protocolOrAllergy;
  final String lastScanText;
  final String statusBadge;
  final bool hasAllergyRisk;
  final bool isOverCalorie;
  final bool hasCriticalAlert;
  final String? criticalAlertTime;
  final String? criticalAlertNote;

  const PatientItem({
    required this.id,
    required this.name,
    required this.age,
    required this.sex,
    required this.initials,
    this.avatarUrl,
    required this.adherence,
    required this.adherenceLabel,
    required this.consumedKcal,
    required this.ceilingKcal,
    required this.protocolOrAllergy,
    required this.lastScanText,
    required this.statusBadge,
    required this.hasAllergyRisk,
    required this.isOverCalorie,
    this.hasCriticalAlert = false,
    this.criticalAlertTime,
    this.criticalAlertNote,
  });

  factory PatientItem.fromPatient(Patient p) {
    AlertItem? alert;
    for (final a in app.openAlerts) {
      if (a.pid == p.id && a.type == 'allergy') {
        alert = a;
        break;
      }
    }
    final surplus = p.consumed - p.ceiling;
    return PatientItem(
      id: p.id,
      name: p.name,
      age: p.age,
      sex: p.sex.isEmpty
          ? ''
          : '${p.sex[0].toUpperCase()}${p.sex.substring(1)}',
      initials: p.initials,
      adherence: p.adh,
      adherenceLabel: alert != null ? 'Needs Review' : p.status,
      consumedKcal: p.consumed,
      ceilingKcal: p.ceiling,
      protocolOrAllergy: p.allergy ? 'Allergies: ${p.allergyTxt}' : p.plan,
      lastScanText: 'Last meal: ${p.last}',
      statusBadge: p.over ? '+$surplus kcal over target' : p.status,
      hasAllergyRisk: p.allergy,
      isOverCalorie: p.over,
      hasCriticalAlert: alert != null,
      criticalAlertTime: alert?.time,
      criticalAlertNote: alert == null
          ? null
          : '${alert.title}${alert.item == null ? '' : ' (${alert.item})'}',
    );
  }
}

class PatientsDirectoryScreen extends StatefulWidget {
  const PatientsDirectoryScreen({super.key});

  @override
  State<PatientsDirectoryScreen> createState() =>
      _PatientsDirectoryScreenState();
}

class _PatientsDirectoryScreenState extends State<PatientsDirectoryScreen> {
  static const Color _bgPage = Color(0xFFF8FAFC);
  static const Color _cardWhite = Color(0xFFFFFFFF);
  static const Color _borderSoft = Color(0xFFE2E8F0);
  static const Color _textPrimary = Color(0xFF0F172A);
  static const Color _textMuted = Color(0xFF64748B);
  static const Color _greenPrimary = Color(0xFF15803D);
  static const Color _greenBadgeBg = Color(0xFFDCFCE7);
  static const Color _redPrimary = Color(0xFFB91C1C);
  static const Color _redSoftBg = Color(0xFFFEF2F2);
  static const Color _redBorder = Color(0xFFFECACA);
  static const Color _purpleBadgeBg = Color(0xFFEEF2FF);
  static const Color _purpleText = Color(0xFF4338CA);
  static const Color _amberText = Color(0xFFD97706);

  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'all';
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _copyClinicCode() {
    final code = LocalAuthService.instance.currentUser?.clinicCode;
    if (code == null) return;
    Clipboard.setData(ClipboardData(text: code));
    LocalAuthService.instance.showMessage(
      'Clinic code $code copied. Share it with your patient.',
    );
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: app, builder: (_, __) => _content());

  Widget _content() {
    final patients = app.patients.map(PatientItem.fromPatient).toList();
    final allergyCount = patients.where((p) => p.hasAllergyRisk).length;
    final overCalorieCount = patients.where((p) => p.isOverCalorie).length;
    final alertCount = patients
        .where((p) => p.hasCriticalAlert || p.hasAllergyRisk)
        .length;
    final avgAdherence = patients.isEmpty
        ? 0
        : (patients.map((p) => p.adherence).reduce((a, b) => a + b) /
                  patients.length)
              .round();

    final filteredPatients = patients.where((p) {
      final matchesFilter = switch (_selectedFilter) {
        'allergy' => p.hasAllergyRisk,
        'over' => p.isOverCalorie,
        _ => true,
      };
      final hay = '${p.name} ${p.id} ${p.protocolOrAllergy}'.toLowerCase();
      final matchesQuery = hay.contains(_query.trim().toLowerCase());
      return matchesFilter && matchesQuery;
    }).toList();

    return Scaffold(
      backgroundColor: _bgPage,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: app.loadDoctorData,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              _buildTopBar(),
              const SizedBox(height: 16),
              _buildTitleRow(),
              const SizedBox(height: 14),
              _buildSummaryRow(
                totalCount: patients.length,
                alertCount: alertCount,
                avgAdherence: avgAdherence,
              ),
              const SizedBox(height: 12),
              _buildSearchField(),
              const SizedBox(height: 10),
              _buildFilterPills(
                totalCount: patients.length,
                allergyCount: allergyCount,
                overCount: overCalorieCount,
              ),
              const SizedBox(height: 14),
              if (app.doctorError != null)
                ErrorBanner(
                  message: app.doctorError!,
                  onRetry: app.loadDoctorData,
                ),
              if (app.doctorLoading && patients.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (filteredPatients.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      'No matching patients found.',
                      style: TextStyle(color: _textMuted, fontSize: 14),
                    ),
                  ),
                )
              else
                for (final patient in filteredPatients)
                  _buildPatientCard(patient),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        Stack(
          children: [
            const CircleAvatar(
              radius: 20,
              backgroundColor: Color(0xFFE2E8F0),
              child: Icon(Icons.person, color: _textPrimary),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981),
                  shape: BoxShape.circle,
                  border: Border.all(color: _cardWhite, width: 1.5),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                app.doctorName,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _greenBadgeBg,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'VERIFIED CLINICIAN',
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: _greenPrimary,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        Stack(
          children: [
            IconButton(
              onPressed: () {},
              icon: const Icon(Icons.notifications_none, color: _textPrimary),
            ),
            Positioned(
              right: 11,
              top: 11,
              child: Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: _redPrimary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(width: 4),
        InkWell(
          onTap: _copyClinicCode,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF065F46),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.person_add_alt_1,
                  size: 14,
                  color: Colors.white,
                ),
                const SizedBox(width: 4),
                const Text(
                  '+ Invite',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  LocalAuthService.instance.currentUser?.clinicCode ?? '',
                  style: const TextStyle(
                    color: Color(0xFFA7F3D0),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTitleRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Patients Directory',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: _textPrimary,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Real-time dietary monitoring & allergen telemetry',
                style: TextStyle(fontSize: 12, color: _textMuted),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: _greenBadgeBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Text(
            'Active\nPortal',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _greenPrimary,
              height: 1.15,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryRow({
    required int totalCount,
    required int alertCount,
    required int avgAdherence,
  }) {
    return Row(
      children: [
        _SummaryBox(
          title: 'Total',
          value: '$totalCount',
          subtitle: 'Active Rx',
          valueColor: _textPrimary,
          borderColor: _borderSoft,
          bgColor: _cardWhite,
          trailingIcon: Icons.circle,
          trailingColor: const Color(0xFF10B981),
        ),
        const SizedBox(width: 8),
        _SummaryBox(
          title: 'Alerts',
          value: '$alertCount',
          subtitle: 'Immediate',
          valueColor: _redPrimary,
          borderColor: _redBorder,
          bgColor: _redSoftBg,
          trailingIcon: Icons.error,
          trailingColor: _redPrimary,
        ),
        const SizedBox(width: 8),
        _SummaryBox(
          title: 'Adherence',
          value: '$avgAdherence%',
          subtitle: '+3% vs wk',
          valueColor: _textPrimary,
          borderColor: _borderSoft,
          bgColor: _cardWhite,
          trailingIcon: Icons.trending_up,
          trailingColor: _greenPrimary,
          subtitleColor: _greenPrimary,
        ),
      ],
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: (val) => setState(() => _query = val),
      decoration: InputDecoration(
        hintText: 'Search patient by name or ID...',
        hintStyle: const TextStyle(color: _textMuted, fontSize: 13),
        prefixIcon: const Icon(Icons.search, color: _textMuted, size: 20),
        filled: true,
        fillColor: _cardWhite,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 10,
          horizontal: 12,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _borderSoft),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _greenPrimary),
        ),
      ),
    );
  }

  Widget _buildFilterPills({
    required int totalCount,
    required int allergyCount,
    required int overCount,
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FilterPill(
            label: 'All ($totalCount)',
            selected: _selectedFilter == 'all',
            selectedBg: _textPrimary,
            onTap: () => setState(() => _selectedFilter = 'all'),
          ),
          const SizedBox(width: 8),
          _FilterPill(
            label: 'Allergy Risk ($allergyCount)',
            selected: _selectedFilter == 'allergy',
            selectedBg: _redPrimary,
            showDot: true,
            onTap: () => setState(() => _selectedFilter = 'allergy'),
          ),
          const SizedBox(width: 8),
          _FilterPill(
            label: 'Over-calorie ($overCount)',
            selected: _selectedFilter == 'over',
            selectedBg: _amberText,
            onTap: () => setState(() => _selectedFilter = 'over'),
          ),
        ],
      ),
    );
  }

  Widget _buildPatientCard(PatientItem p) {
    final progress = (p.consumedKcal / (p.ceilingKcal == 0 ? 1 : p.ceilingKcal))
        .clamp(0.0, 1.0);
    final barColor = p.isOverCalorie
        ? _amberText
        : p.hasCriticalAlert
        ? _amberText
        : _greenPrimary;

    final pillBg = p.hasCriticalAlert
        ? _redSoftBg
        : p.isOverCalorie
        ? _purpleBadgeBg
        : _greenBadgeBg;
    final pillFg = p.hasCriticalAlert
        ? _redPrimary
        : p.isOverCalorie
        ? _purpleText
        : _greenPrimary;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _cardWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: p.hasCriticalAlert ? _redPrimary : _borderSoft,
          width: p.hasCriticalAlert ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: () => showTargetsSheet(context, p.id),
        borderRadius: BorderRadius.circular(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (p.hasCriticalAlert)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: const BoxDecoration(
                  color: _redPrimary,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.white,
                      size: 15,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'CRITICAL ALLERGY ALERT',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    if (p.criticalAlertTime != null)
                      Text(
                        p.criticalAlertTime!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: const Color(0xFFF1F5F9),
                        child: Text(
                          p.initials,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _textPrimary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    p.name,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: _textPrimary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  p.id,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: _textMuted,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '${p.age} yrs, ${p.sex}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: _textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: _textMuted),
                    ],
                  ),
                  if (p.hasCriticalAlert && p.criticalAlertNote != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _redSoftBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _redBorder),
                      ),
                      child: Text(
                        p.criticalAlertNote!,
                        style: const TextStyle(
                          color: _redPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          p.hasCriticalAlert
                              ? p.adherenceLabel
                              : '${p.adherence}% Adherence • ${p.adherenceLabel}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: pillFg,
                          ),
                        ),
                      ),
                      Text(
                        '${p.consumedKcal} / ${p.ceilingKcal} kcal',
                        style: const TextStyle(fontSize: 11, color: _textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: const Color(0xFFE2E8F0),
                      valueColor: AlwaysStoppedAnimation<Color>(barColor),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          p.protocolOrAllergy,
                          style: const TextStyle(
                            fontSize: 12,
                            color: _textMuted,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        p.statusBadge,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: p.isOverCalorie ? _amberText : _greenPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    p.lastScanText,
                    style: const TextStyle(fontSize: 11, color: _textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryBox extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final Color valueColor;
  final Color borderColor;
  final Color bgColor;
  final IconData trailingIcon;
  final Color trailingColor;
  final Color? subtitleColor;

  const _SummaryBox({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.valueColor,
    required this.borderColor,
    required this.bgColor,
    required this.trailingIcon,
    required this.trailingColor,
    this.subtitleColor,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                  ),
                ),
                Icon(trailingIcon, size: 13, color: trailingColor),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: valueColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: subtitleColor ?? const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color selectedBg;
  final bool showDot;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.selectedBg,
    required this.onTap,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? selectedBg : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? selectedBg : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showDot) ...[
              Container(
                width: 6,
                height: 6,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: selected ? Colors.white : const Color(0xFFB91C1C),
                  shape: BoxShape.circle,
                ),
              ),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
