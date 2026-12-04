import 'package:flutter/material.dart';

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

  factory PatientItem.fromJson(Map<String, dynamic> json) => PatientItem(
    id: json['id'] as String,
    name: json['name'] as String,
    age: json['age'] as int,
    sex: json['sex'] as String,
    initials: json['initials'] as String,
    avatarUrl: json['avatarUrl'] as String?,
    adherence: json['adherence'] as int,
    adherenceLabel: json['adherenceLabel'] as String,
    consumedKcal: json['consumedKcal'] as int,
    ceilingKcal: json['ceilingKcal'] as int,
    protocolOrAllergy: json['protocolOrAllergy'] as String,
    lastScanText: json['lastScanText'] as String,
    statusBadge: json['statusBadge'] as String,
    hasAllergyRisk: json['hasAllergyRisk'] as bool? ?? false,
    isOverCalorie: json['isOverCalorie'] as bool? ?? false,
    hasCriticalAlert: json['hasCriticalAlert'] as bool? ?? false,
    criticalAlertTime: json['criticalAlertTime'] as String?,
    criticalAlertNote: json['criticalAlertNote'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'age': age,
    'sex': sex,
    'initials': initials,
    'avatarUrl': avatarUrl,
    'adherence': adherence,
    'adherenceLabel': adherenceLabel,
    'consumedKcal': consumedKcal,
    'ceilingKcal': ceilingKcal,
    'protocolOrAllergy': protocolOrAllergy,
    'lastScanText': lastScanText,
    'statusBadge': statusBadge,
    'hasAllergyRisk': hasAllergyRisk,
    'isOverCalorie': isOverCalorie,
    'hasCriticalAlert': hasCriticalAlert,
    'criticalAlertTime': criticalAlertTime,
    'criticalAlertNote': criticalAlertNote,
  };
}

class PatientsRepository {
  Future<List<PatientItem>> fetchPatients({
    String? query,
    String? filter,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return _mockPatients;
  }

  static const List<PatientItem> _mockPatients = [
    PatientItem(
      id: '#AL-8492',
      name: 'Alex Johnson',
      age: 28,
      sex: 'Male',
      initials: 'AJ',
      adherence: 94,
      adherenceLabel: 'High Compliance',
      consumedKcal: 1240,
      ceilingKcal: 1850,
      protocolOrAllergy: 'Peanut / Tree Nut Protocol Active',
      lastScanText: 'Last scan: 12:40 PM (Grilled Salmon)',
      statusBadge: 'In Target',
      hasAllergyRisk: true,
      isOverCalorie: false,
    ),
    PatientItem(
      id: '#ML-3319',
      name: 'Michael Lin',
      age: 34,
      sex: 'Male',
      initials: 'ML',
      adherence: 86,
      adherenceLabel: 'Needs Immediate Review',
      consumedKcal: 1580,
      ceilingKcal: 1600,
      protocolOrAllergy: 'Shellfish Restriction Active',
      lastScanText: 'Last scan: 1:15 PM (Lunch Scan)',
      statusBadge: 'Needs Immediate Review',
      hasAllergyRisk: true,
      isOverCalorie: false,
      hasCriticalAlert: true,
      criticalAlertTime: '1:15 PM',
      criticalAlertNote:
          'Shellfish Cross-Contamination Flagged in Lunch Scan (1:15 PM)',
    ),
    PatientItem(
      id: '#MM-9042',
      name: 'Marcus Miller',
      age: 42,
      sex: 'Male',
      initials: 'MM',
      adherence: 88,
      adherenceLabel: 'Moderate',
      consumedKcal: 2100,
      ceilingKcal: 1950,
      protocolOrAllergy: 'Type-2 Glycemic Management',
      lastScanText: '+150 kcal over Rx',
      statusBadge: '+150 kcal over Rx',
      hasAllergyRisk: false,
      isOverCalorie: true,
    ),
    PatientItem(
      id: '#SJ-5120',
      name: 'Sam Jenkins',
      age: 31,
      sex: 'Male',
      initials: 'SJ',
      adherence: 97,
      adherenceLabel: 'Excellent',
      consumedKcal: 980,
      ceilingKcal: 1700,
      protocolOrAllergy: 'Anti-Inflammatory Mediterranean',
      lastScanText: 'Last scan: 11:20 AM (Greek Bowl)',
      statusBadge: 'On Schedule',
      hasAllergyRisk: false,
      isOverCalorie: false,
    ),
  ];
}

class PatientsDirectoryScreen extends StatefulWidget {
  final PatientsRepository repository;
  final String doctorName;
  final String doctorRole;
  final String inviteCode;
  final VoidCallback? onTapPatient;
  final VoidCallback? onTapInvite;

  PatientsDirectoryScreen({
    super.key,
    PatientsRepository? repository,
    this.doctorName = 'Dr. David Vance',
    this.doctorRole = 'CLINICAL DIETITIAN',
    this.inviteCode = 'DOC-8849',
    this.onTapPatient,
    this.onTapInvite,
  }) : repository = repository ?? PatientsRepository();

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
  List<PatientItem> _patients = const [];
  bool _loading = true;
  String _selectedFilter = 'all';
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPatients() async {
    setState(() => _loading = true);
    final data = await widget.repository.fetchPatients(
      query: _query,
      filter: _selectedFilter,
    );
    if (!mounted) return;
    setState(() {
      _patients = data;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final allergyCount = _patients.where((p) => p.hasAllergyRisk).length;
    final overCalorieCount = _patients.where((p) => p.isOverCalorie).length;
    final alertCount = _patients
        .where((p) => p.hasCriticalAlert || p.hasAllergyRisk)
        .length;
    final avgAdherence = _patients.isEmpty
        ? 0
        : (_patients.map((p) => p.adherence).reduce((a, b) => a + b) /
                  _patients.length)
              .round();

    final filteredPatients = _patients.where((p) {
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
          onRefresh: _loadPatients,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              _buildTopBar(),
              const SizedBox(height: 16),
              _buildTitleRow(),
              const SizedBox(height: 14),
              _buildSummaryRow(
                totalCount: _patients.length,
                alertCount: alertCount,
                avgAdherence: avgAdherence,
              ),
              const SizedBox(height: 12),
              _buildSearchField(),
              const SizedBox(height: 10),
              _buildFilterPills(
                totalCount: _patients.length,
                allergyCount: allergyCount,
                overCount: overCalorieCount,
              ),
              const SizedBox(height: 14),
              if (_loading)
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
                widget.doctorName,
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
                  widget.doctorRole,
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
          onTap: widget.onTapInvite,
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
                  widget.inviteCode,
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
        onTap: widget.onTapPatient,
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
