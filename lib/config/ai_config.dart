/// Centralized configuration for the deployed FoodLens AI FastAPI service.
///
/// Provide values via `--dart-define-from-file=.env` or explicit `--dart-define`:
///   AI_SERVICE_URL=https://...
///   AI_TIMEOUT_MS=60000
///
/// Includes a safe default URL so the app still works if someone forgets the flag.
class AiConfig {
  AiConfig._();

  static const String _rawBaseUrl = String.fromEnvironment(
    'AI_SERVICE_URL',
    defaultValue: 'https://foodlens-production-aa1441af.up.railway.app',
  );
  static const int timeoutMs = int.fromEnvironment(
    'AI_TIMEOUT_MS',
    defaultValue: 60000,
  );

  /// Base URL with any trailing slash stripped.
  static String get baseUrl {
    final trimmed = _rawBaseUrl.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static bool get isConfigured => baseUrl.isNotEmpty;

  static Duration get timeout => Duration(milliseconds: timeoutMs);

  static const int maxImageBytes = 10 * 1024 * 1024; // 10 MB
}
