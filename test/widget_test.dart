import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_application_1/services/allergen_scan_service.dart';
import 'package:flutter_application_1/services/api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemoryTokenStore implements TokenStore {
  _MemoryTokenStore([this.token]);
  String? token;

  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String value) async => token = value;
  @override
  Future<void> clear() async => token = null;
}

ApiService _api(MockClientHandler handler, _MemoryTokenStore store) =>
    ApiService(
      client: MockClient(handler),
      tokenStore: store,
      baseUrl: 'http://test',
    );

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0]);

void main() {
  test('sends the token with every request', () async {
    late http.Request sent;
    final api = _api((request) async {
      sent = request;
      return http.Response('{"meals":[]}', 200);
    }, _MemoryTokenStore('abc'));

    await api.get('/api/meals', query: {'date': 'all'});

    expect(sent.headers['Authorization'], 'Bearer abc');
    expect(sent.url.toString(), 'http://test/api/meals?date=all');
  });

  test('401 clears the token and ends the session once', () async {
    final store = _MemoryTokenStore('old');
    final api = _api(
      (_) async => http.Response('{"error":"Invalid or expired token"}', 401),
      store,
    );
    var ended = 0;
    api.onSessionEnded = (_) => ended++;

    await expectLater(
      api.get('/api/auth/me'),
      throwsA(isA<ApiException>().having((e) => e.sessionEnded, 'ended', true)),
    );
    expect(store.token, isNull);
    expect(ended, 1);
  });

  test('a network error keeps the user logged in', () async {
    final store = _MemoryTokenStore('abc');
    final api = _api((_) async => throw http.ClientException('down'), store);

    await expectLater(
      api.get('/api/auth/me'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 0)),
    );
    expect(store.token, 'abc');
  });

  test('uploads the photo with its image type and reads all guesses', () async {
    late http.Request sent;
    final api = _api((request) async {
      sent = request;
      return http.Response(
        jsonEncode({
          'scanId': 'scan-1',
          'lowConfidence': true,
          'predictions': [
            {
              'label': 'pizza',
              'name': 'Pizza',
              'matchPercent': 41.5,
              'calories': 660,
              'portionGrams': 260,
              'typicalAllergens': ['Gluten', 'Dairy'],
              'matchedAllergens': ['Dairy'],
            },
            {'label': 'lasagna', 'name': 'Lasagna', 'matchedAllergens': []},
          ],
        }),
        200,
      );
    }, _MemoryTokenStore('abc'));

    final result = await AllergenScanService(api: api).evaluateScan(_jpeg);

    final body = latin1.decode(sent.bodyBytes);
    expect(body, contains('name="file"'));
    expect(body.toLowerCase(), contains('content-type: image/jpeg'));
    expect(result.lowConfidence, isTrue);
    expect(result.candidates, hasLength(2));
    expect(result.candidates.first.hasAllergyConflict, isTrue);
    expect(result.candidates.last.hasAllergyConflict, isFalse);
  });

  test('rejects files that are not photos', () {
    final api = _api(
      (_) async => http.Response('{}', 200),
      _MemoryTokenStore('abc'),
    );
    expect(
      api.uploadImage('/x', Uint8List.fromList([1, 2, 3, 4, 5])),
      throwsA(isA<ApiException>()),
    );
  });
}
