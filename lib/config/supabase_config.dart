import 'package:supabase_flutter/supabase_flutter.dart';

/// Centralized Supabase configuration for Food Lens.
///
/// Only the client-safe Publishable Key is allowed in Flutter.
/// Override at build/run time with:
///   --dart-define=SUPABASE_URL=...
///   --dart-define=SUPABASE_PUBLISHABLE_KEY=...
class SupabaseConfig {
  SupabaseConfig._();

  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://arudahiavaljnijguzlm.supabase.co',
  );

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_fuJm7NNsZA-kum-AmyuJLw_iQUj1KjG',
  );

  static bool get isConfigured =>
      url.trim().isNotEmpty && publishableKey.trim().isNotEmpty;

  static SupabaseClient get client => Supabase.instance.client;

  static String? get currentUserId => client.auth.currentUser?.id;

  /// Returns a clean user-facing message for Supabase/PostgREST errors.
  static String formatError(Object error) {
    if (error is AuthException) return error.message;
    if (error is PostgrestException) {
      if (error.code == '42501') {
        return 'Permission denied by database security policy.';
      }
      if (error.code == '23505') {
        return 'A record with these details already exists.';
      }
      if (error.code == 'PGRST116') {
        return 'The requested record was not found.';
      }
      return error.message;
    }
    final text = error.toString();
    return text.startsWith('Exception: ') ? text.substring(11) : text;
  }
}
