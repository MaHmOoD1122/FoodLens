import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

/// Error with a message that can be shown to the user as it is.
class ApiException implements Exception {
  const ApiException(
    this.statusCode,
    this.message, {
    this.sessionEnded = false,
  });

  /// HTTP status, or 0 when the server could not be reached.
  final int statusCode;
  final String message;

  /// True when the user was logged out and sent back to the login screen.
  final bool sessionEnded;

  @override
  String toString() => message;
}

String apiErrorText(Object error) => error is ApiException
    ? error.message
    : 'Something went wrong. Please try again.';

abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  static const _key = 'foodlens_jwt';
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } catch (_) {
      // Unreadable storage (for example after a reinstall): log in again.
      await clear();
      return null;
    }
  }

  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
    } catch (e) {
      debugPrint('Could not clear the saved token: $e');
    }
  }
}

/// The only place in the app that talks to the backend.
///
/// Change the address with:
///   flutter run --dart-define=API_URL=http://192.168.1.10:5000
class ApiService {
  ApiService({http.Client? client, TokenStore? tokenStore, String? baseUrl})
    : _client = client ?? http.Client(),
      _tokenStore = tokenStore ?? SecureTokenStore(),
      _baseUrl = baseUrl ?? defaultBaseUrl;

  static final ApiService instance = ApiService();

  static const String _configuredUrl = String.fromEnvironment('API_URL');
  static const Duration _timeout = Duration(seconds: 15);
  // Longer than the 30s that the backend waits for the AI service.
  static const Duration _uploadTimeout = Duration(seconds: 40);
  static const int maxImageBytes = 10 * 1024 * 1024;

  static String get defaultBaseUrl {
    if (_configuredUrl.isNotEmpty) {
      return _configuredUrl.replaceAll(RegExp(r'/+$'), '');
    }
    // 10.0.2.2 is how the Android emulator reaches the PC's localhost.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:5000';
    }
    return 'http://localhost:5000';
  }

  final http.Client _client;
  final TokenStore _tokenStore;
  final String _baseUrl;

  String? _token;
  bool _tokenLoaded = false;

  /// Called once when the backend rejects the saved login.
  void Function(String message)? onSessionEnded;

  Future<String?> _readToken() async {
    if (!_tokenLoaded) {
      _token = await _tokenStore.read();
      _tokenLoaded = true;
    }
    return _token;
  }

  Future<bool> hasToken() async => (await _readToken()) != null;

  Future<void> saveToken(String token) async {
    _token = token;
    _tokenLoaded = true;
    await _tokenStore.write(token);
  }

  Future<void> clearToken() async {
    _token = null;
    _tokenLoaded = true;
    await _tokenStore.clear();
  }

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$_baseUrl$path').replace(queryParameters: query);

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    bool auth = true,
  }) => _send('GET', path, query: query, auth: auth);

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) => _send('POST', path, body: body, auth: auth);

  Future<Map<String, dynamic>> put(String path, {Map<String, dynamic>? body}) =>
      _send('PUT', path, body: body);

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
  }) => _send('PATCH', path, body: body);

  Future<Map<String, dynamic>> delete(String path) => _send('DELETE', path);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    bool auth = true,
  }) async {
    final request = http.Request(method, _uri(path, query));
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    return _run(request, auth: auth, timeout: _timeout);
  }

  /// Uploads a photo in the multipart field `file`.
  Future<Map<String, dynamic>> uploadImage(String path, Uint8List bytes) async {
    if (bytes.length > maxImageBytes) {
      throw const ApiException(413, 'This photo is larger than 10 MB.');
    }
    final type = imageTypeOf(bytes);
    if (type == null) {
      throw const ApiException(400, 'Please use a JPG, PNG or WEBP photo.');
    }
    final request = http.MultipartRequest('POST', _uri(path))
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: 'meal.${type == 'jpeg' ? 'jpg' : type}',
          contentType: MediaType('image', type),
        ),
      );
    return _run(request, auth: true, timeout: _uploadTimeout);
  }

  /// Reads the real type from the file's first bytes. The backend rejects
  /// uploads that have no image content type.
  static String? imageTypeOf(Uint8List b) {
    if (b.length > 3 && b[0] == 0xFF && b[1] == 0xD8) return 'jpeg';
    if (b.length > 4 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E) {
      return 'png';
    }
    if (b.length > 12 &&
        b[0] == 0x52 &&
        b[1] == 0x49 &&
        b[8] == 0x57 &&
        b[9] == 0x45) {
      return 'webp';
    }
    return null;
  }

  Future<Map<String, dynamic>> _run(
    http.BaseRequest request, {
    required bool auth,
    required Duration timeout,
  }) async {
    String? usedToken;
    if (auth) {
      usedToken = await _readToken();
      if (usedToken == null) {
        throw const ApiException(401, 'Please log in first.');
      }
      request.headers['Authorization'] = 'Bearer $usedToken';
    }
    request.headers['Accept'] = 'application/json';
    // Skips the notice page that free ngrok addresses show to browsers.
    request.headers['ngrok-skip-browser-warning'] = '1';

    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      throw const ApiException(
        0,
        'The server took too long to answer. Please try again.',
      );
    } catch (e) {
      debugPrint('Request to ${request.url} failed: $e');
      throw ApiException(
        0,
        'Cannot reach the server at $_baseUrl. '
        'Check that the backend is running.',
      );
    }

    Map<String, dynamic> json = const {};
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) json = decoded;
    } catch (_) {
      // Handled below by the status code.
    }

    final status = response.statusCode;
    if (status >= 200 && status < 300) return json;

    final serverMessage = json['error'] as String?;
    final suspended =
        status == 403 && (serverMessage ?? '').contains('suspended');
    if (auth && (status == 401 || suspended)) {
      final message = suspended
          ? 'This account is suspended.'
          : 'Your session has expired. Please log in again.';
      // Several requests can fail together; log out only once.
      if (_token != null && _token == usedToken) {
        await clearToken();
        onSessionEnded?.call(message);
      }
      throw ApiException(status, message, sessionEnded: true);
    }
    throw ApiException(
      status,
      status == 503
          ? 'The food recognition service is not running. Please try again later.'
          : serverMessage ?? 'Server error ($status). Please try again.',
    );
  }
}
