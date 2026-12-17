import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/auth/api_transport.dart';
import 'package:isyaratqu_frontend/app/auth/auth_api.dart';
import 'package:isyaratqu_frontend/app/auth/auth_api_client.dart';

class _MemoryTokenStorage implements AuthTokenStorage {
  String? token;

  @override
  String? read() => token;

  @override
  void write(String value) => token = value;

  @override
  void clear() => token = null;
}

class _FakeTransport implements ApiTransport {
  _FakeTransport(this.response);

  final ApiTransportResponse Function() response;
  Uri? uri;
  String? method;
  Map<String, Object?>? body;
  String? bearerToken;

  @override
  Future<ApiTransportResponse> send({
    required Uri uri,
    required String method,
    Map<String, Object?>? body,
    String? bearerToken,
  }) async {
    this.uri = uri;
    this.method = method;
    this.body = body;
    this.bearerToken = bearerToken;
    return response();
  }
}

void main() {
  final token = List.filled(64, 'a').join();
  final user = {
    'id': 8,
    'username': 'naya_1',
    'display_name': 'Naya',
    'roles': ['learner'],
  };

  test(
    'login sends backend contract and stores returned bearer token',
    () async {
      final storage = _MemoryTokenStorage();
      final transport = _FakeTransport(
        () => ApiTransportResponse(
          statusCode: 200,
          body: jsonEncode({
            'success': true,
            'data': {
              'access_token': token,
              'token_type': 'Bearer',
              'expires_at': '2026-12-15T00:00:00Z',
              'user': user,
            },
          }),
        ),
      );
      final api = AuthApiClient(
        baseUri: Uri.parse('http://localhost:8000'),
        transport: transport,
        tokenStorage: storage,
      );

      final session = await api.login(
        username: 'naya_1',
        password: 'secret123',
      );

      expect(transport.uri, Uri.parse('http://localhost:8000/api/auth/login'));
      expect(transport.method, 'POST');
      expect(transport.body, {'username': 'naya_1', 'password': 'secret123'});
      expect(session.user.roles, ['learner']);
      expect(session.user.displayName, 'Naya');
      expect(storage.token, token);
    },
  );

  test('registration posts only the supported backend fields', () async {
    final transport = _FakeTransport(
      () => ApiTransportResponse(
        statusCode: 201,
        body: jsonEncode({
          'success': true,
          'message': 'Akun berhasil dibuat.',
          'data': {'user': user},
        }),
      ),
    );
    final api = AuthApiClient(
      baseUri: Uri.parse('http://localhost:8000'),
      transport: transport,
      tokenStorage: _MemoryTokenStorage(),
    );

    final receipt = await api.register(
      displayName: 'Naya',
      username: 'naya_1',
      password: 'secret123',
    );

    expect(transport.uri, Uri.parse('http://localhost:8000/api/auth/register'));
    expect(transport.body, {
      'display_name': 'Naya',
      'username': 'naya_1',
      'password': 'secret123',
    });
    expect(receipt.message, 'Akun berhasil dibuat.');
    expect(receipt.displayName, 'Naya');
  });

  test('current user sends stored token and parses backend identity', () async {
    final storage = _MemoryTokenStorage()..token = token;
    final transport = _FakeTransport(
      () => ApiTransportResponse(
        statusCode: 200,
        body: jsonEncode({
          'success': true,
          'data': {'user': user},
        }),
      ),
    );
    final api = AuthApiClient(
      baseUri: Uri.parse('http://localhost:8000'),
      transport: transport,
      tokenStorage: storage,
    );

    final current = await api.currentUser();

    expect(transport.uri, Uri.parse('http://localhost:8000/api/auth/me'));
    expect(transport.method, 'GET');
    expect(transport.bearerToken, token);
    expect(current.id, 8);
  });

  test(
    'login surfaces safe backend rejection and does not store a token',
    () async {
      final storage = _MemoryTokenStorage();
      final transport = _FakeTransport(
        () => const ApiTransportResponse(
          statusCode: 401,
          body: '{"success":false,"message":"Nama pengguna atau kata sandi salah."}',
        ),
      );
      final api = AuthApiClient(
        baseUri: Uri.parse('http://localhost:8000'),
        transport: transport,
        tokenStorage: storage,
      );

      await expectLater(
        api.login(username: 'naya_1', password: 'wrong123'),
        throwsA(
          isA<AuthApiException>().having(
            (error) => error.message,
            'message',
            'Nama pengguna atau kata sandi salah.',
          ),
        ),
      );
      expect(storage.token, isNull);
    },
  );

  test('network failures become a retryable user-safe API error', () async {
    final transport = _FakeTransport(() => throw const ApiNetworkException());
    final api = AuthApiClient(
      baseUri: Uri.parse('http://localhost:8000'),
      transport: transport,
      tokenStorage: _MemoryTokenStorage(),
    );

    await expectLater(
      api.login(username: 'naya_1', password: 'secret123'),
      throwsA(
        isA<AuthApiException>().having(
          (error) => error.message,
          'message',
          'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.',
        ),
      ),
    );
  });

  test('logout calls backend and clears local token', () async {
    final storage = _MemoryTokenStorage()..token = token;
    final transport = _FakeTransport(
      () => const ApiTransportResponse(
        statusCode: 200,
        body: '{"success":true,"message":"Berhasil keluar."}',
      ),
    );
    final api = AuthApiClient(
      baseUri: Uri.parse('http://localhost:8000'),
      transport: transport,
      tokenStorage: storage,
    );

    await api.logout();

    expect(transport.uri, Uri.parse('http://localhost:8000/api/auth/logout'));
    expect(transport.bearerToken, token);
    expect(storage.token, isNull);
  });
}
