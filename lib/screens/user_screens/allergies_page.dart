import 'package:flutter/material.dart';

import '../../config/supabase_config.dart';
import '../../models.dart';
import '../../repositories/allergy_repository.dart';
import '../../services/local_auth_service.dart';
import '../../theme.dart';
import 'goal_page.dart';

class AllergiesPage extends StatefulWidget {
  final OnboardingData data;
  final bool editMode;
  const AllergiesPage({
    super.key,
    required this.data,
    this.editMode = false,
  });
  @override
  State<AllergiesPage> createState() => _AllergiesPageState();
}

class _AllergiesPageState extends State<AllergiesPage> {
  final AllergyRepository _allergyRepo = AllergyRepository();
  List<Allergen> _catalog = allergens;
  bool _loading = false;
  bool _saving = false;
  String? _error;
  String query = '';
  OnboardingData get d => widget.data;

  @override
  void initState() {
    super.initState();
    _loadAllergens();
  }

  Future<void> _loadAllergens() async {
    // Load live catalog when authenticated (RLS restricts public.allergens to authenticated).
    if (SupabaseConfig.currentUserId == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _allergyRepo.getAllergens();
      if (!mounted) return;
      if (rows.isNotEmpty) {
        setState(() {
          _catalog = rows
              .map(
                (r) => Allergen(
                  r.allergenName,
                  r.note,
                  iconForAllergen(r.allergenName),
                  id: r.allergenId,
                  highAlert: r.highAlert,
                ),
              )
              .toList();
        });
      }
      if (widget.editMode) {
        final userAllergies =
            await _allergyRepo.getUserAllergies(SupabaseConfig.currentUserId!);
        if (!mounted) return;
        setState(() {
          d.allergies
            ..clear()
            ..addAll(userAllergies.map((a) => a.allergenName));
          d.noAllergies = userAllergies.isEmpty;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = SupabaseConfig.formatError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleContinue() async {
    if (!widget.editMode) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => GoalPage(data: d)),
      );
      return;
    }

    final userId = SupabaseConfig.currentUserId;
    if (userId == null) return;
    setState(() => _saving = true);
    try {
      await _allergyRepo.syncUserAllergiesByNames(
        userId: userId,
        allergenNames: d.allergies,
        noAllergies: d.noAllergies,
      );
      await LocalAuthService.instance.refreshCurrentUser();
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(SupabaseConfig.formatError(e)),
          backgroundColor: C.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool get hasHighAlert =>
      _catalog.any((a) => a.highAlert && d.allergies.contains(a.name));

  void toggle(String name) => setState(() {
    d.allergies.contains(name)
        ? d.allergies.remove(name)
        : d.allergies.add(name);
    d.noAllergies = false;
  });

  void toggleNone() => setState(() {
    d.noAllergies = !d.noAllergies;
    if (d.noAllergies) d.allergies.clear();
  });

  Widget _card({
    required Widget child,
    bool selected = false,
    VoidCallback? onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: selected ? C.greenTint : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? C.green : C.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final list = _catalog
        .where((a) => a.name.toLowerCase().contains(query.toLowerCase()))
        .toList();

    return Scaffold(
      backgroundColor: C.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: widget.editMode
                        ? () => Navigator.pop(context)
                        : null,
                  ),
                  Expanded(
                    child: Row(
                      children: List.generate(
                        4,
                        (i) => Expanded(
                          child: Container(
                            height: 4,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: i < 1 ? C.green : C.border,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text('1 / 4', style: TextStyle(fontSize: 12)),
                ],
              ),
            ),
            // Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Any food allergies or intolerances?',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'NutriLens AI will instantly flag unsafe ingredients during camera scanning.',
                      style: TextStyle(color: C.sub),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      onChanged: (v) => setState(() => query = v),
                      decoration: InputDecoration(
                        hintText: 'Search allergens (e.g. peanuts, gluten...)',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Common Allergens',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${d.allergies.length} Selected',
                          style: const TextStyle(
                            color: C.green,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: C.red, fontSize: 12),
                        ),
                      ),
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 0.95,
                      children: [
                        for (final a in list)
                          _card(
                            selected: d.allergies.contains(a.name),
                            onTap: () => toggle(a.name),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  a.icon,
                                  color: d.allergies.contains(a.name)
                                      ? C.green
                                      : C.sub,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  a.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  a.note,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: a.highAlert ? C.green : C.sub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _card(
                      onTap: toggleNone,
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text('No allergies or dietary restrictions'),
                          ),
                          Checkbox(
                            value: d.noAllergies,
                            onChanged: (_) => toggleNone(),
                          ),
                        ],
                      ),
                    ),
                    if (hasHighAlert) ...[
                      const SizedBox(height: 12),
                      _card(
                        child: const Row(
                          children: [
                            Icon(Icons.warning_amber_rounded, color: C.orange),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Alert Mode: Strict Warning — scanning will flag any match with red alerts.',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                            Text(
                              'ACTIVE',
                              style: TextStyle(
                                color: C.green,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // Button
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: C.green),
                  onPressed: _saving ? null : _handleContinue,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          widget.editMode ? 'Save Allergies' : 'Complete Setup',
                          style: const TextStyle(fontSize: 16),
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
