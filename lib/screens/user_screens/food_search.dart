import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../load_widgets.dart';
import '../../services/api_service.dart';
import '../../theme.dart';

class FoodItem {
  final String name;
  final String? label;
  final String portion;
  final int portionGrams;
  final int kcal;
  final IconData icon;

  const FoodItem({
    required this.name,
    required this.label,
    required this.portion,
    required this.portionGrams,
    required this.kcal,
    required this.icon,
  });

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    final name = json['name'] as String? ?? 'Food';
    return FoodItem(
      name: name,
      label: json['label'] as String?,
      portion: json['portion'] as String? ?? '',
      portionGrams: (json['portionGrams'] as num?)?.round() ?? 250,
      kcal: (json['kcal'] as num?)?.round() ?? 0,
      icon: _iconFor('$name ${json['mealType'] ?? ''}'.toLowerCase()),
    );
  }

  static IconData _iconFor(String text) {
    const icons = {
      'pizza': LucideIcons.pizza,
      'salad': LucideIcons.salad,
      'soup': LucideIcons.soup,
      'egg': LucideIcons.egg,
      'burger': LucideIcons.beef,
      'steak': LucideIcons.beef,
      'sandwich': LucideIcons.sandwich,
      'toast': LucideIcons.sandwich,
      'apple': LucideIcons.apple,
      'banana': LucideIcons.banana,
      'nuts': LucideIcons.nut,
      'pasta': LucideIcons.wheat,
      'dessert': LucideIcons.cookie,
      'beverage': LucideIcons.cupSoda,
      'breakfast': LucideIcons.croissant,
    };
    for (final entry in icons.entries) {
      if (text.contains(entry.key)) return entry.value;
    }
    return LucideIcons.utensils;
  }
}

class FoodSearchSheet extends StatefulWidget {
  const FoodSearchSheet({super.key});

  @override
  State<FoodSearchSheet> createState() => _FoodSearchSheetState();
}

class _FoodSearchSheetState extends State<FoodSearchSheet> {
  String _q = '';
  Timer? _debounce;
  int _requestId = 0;
  bool _loading = true;
  String? _error;
  List<FoodItem> _results = const [];

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String value) {
    _q = value;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _search);
  }

  Future<void> _search() async {
    // Ignore answers that arrive after a newer search has started.
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    var results = const <FoodItem>[];
    String? error;
    try {
      final json = await ApiService.instance.get(
        '/api/meals/foods',
        query: {'q': _q.trim()},
        auth: false,
      );
      results = [
        for (final raw in json['foods'] as List? ?? const [])
          FoodItem.fromJson(Map<String, dynamic>.from(raw as Map)),
      ];
    } catch (e) {
      error = apiErrorText(e);
    }
    if (!mounted || id != _requestId) return;
    setState(() {
      _loading = false;
      _error = error;
      _results = results;
    });
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    final kb = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: kb),
      child: Container(
        height: MediaQuery.sizeOf(context).height * .8,
        decoration: const BoxDecoration(
          color: C.bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: C.track,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Search food',
                      style: ts(18, w: FontWeight.w800),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(LucideIcons.x, size: 22, color: C.sub),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                autofocus: true,
                onChanged: _onChanged,
                style: ts(14),
                cursorColor: C.green,
                decoration: InputDecoration(
                  hintText: 'Search meals, ingredients...',
                  hintStyle: ts(13, color: C.sub),
                  prefixIcon: const Icon(
                    LucideIcons.search,
                    size: 18,
                    color: C.sub,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: C.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: C.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: C.green, width: 1.5),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _error != null
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ErrorBanner(message: _error!, onRetry: _search),
                      ),
                    )
                  : _loading && results.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : results.isEmpty
                  ? Center(
                      child: Text(
                        'No results for "$_q"',
                        style: ts(13, color: C.sub),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: results.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final f = results[i];
                        return GestureDetector(
                          onTap: () => Navigator.of(context).pop(f),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: C.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: C.greenTint,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(f.icon, size: 20, color: C.green),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        f.name,
                                        style: ts(13, w: FontWeight.w700),
                                      ),
                                      Text(
                                        f.portion,
                                        style: ts(11, color: C.sub),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${f.kcal}',
                                  style: ts(15, w: FontWeight.w800),
                                ),
                                const SizedBox(width: 3),
                                Text('kcal', style: ts(10, color: C.sub)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
