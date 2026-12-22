import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'theme.dart';

/// Shown when loading from the backend failed.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
    decoration: BoxDecoration(
      color: C.redTint,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: C.redBorder),
    ),
    child: Row(
      children: [
        const Icon(Icons.cloud_off_rounded, size: 18, color: C.redDark),
        const SizedBox(width: 10),
        Expanded(
          child: Text(message, style: ts(12, color: C.redDark)),
        ),
        TextButton(
          onPressed: onRetry,
          child: Text(
            'Retry',
            style: ts(12, w: FontWeight.w800, color: C.redDark),
          ),
        ),
      ],
    ),
  );
}

/// The photo the user took or picked. Shows [fallback] when there is none.
class MealPhoto extends StatelessWidget {
  const MealPhoto({super.key, required this.path, required this.fallback});

  final String path;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    if (path.isEmpty) return fallback;
    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    if (kIsWeb) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    return Image.file(
      File(path),
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}
