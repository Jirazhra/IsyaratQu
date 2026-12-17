import 'dart:async';
import 'dart:convert';

import 'api_transport.dart';
import 'api_transport_stub.dart'
    if (dart.library.js_interop) 'api_transport_web.dart'
    as browser;
import 'auth_api.dart';

class AuthApiClient implements AuthApi {
  AuthApiClient({
    Uri? baseUri,
    ApiTransport? transport,
    AuthTokenStorage? tokenStorage,
  }) : _baseUri = baseUri ?? _defaultBaseUri,
       _transport = transport ?? browser.BrowserApiTransport(),
       _tokenStorage = tokenStorage ?? browser.BrowserAuthTokenStorage();

  static final _defaultBaseUri = Uri.parse(
    const String.fromEnvironment(
      'ISYARATQU_API_BASE_URL',
      defaultValue: 'http://127.0.0.1:8000',
    ),
  );

  final Uri _baseUri;
  final ApiTransport _transport;
  final AuthTokenStorage _tokenStorage;

  String? get accessToken => _tokenStorage.read();

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    final response = await _request(
      method: 'POST',
      path: '/api/auth/login',
      body: {'username': username, 'password': password},
    );
    final data = _data(response);
    final userData = _map(data['user']);
    final token = data['access_token'];
    final tokenType = data['token_type'];
    final expiresAtValue = data['expires_at'];

    if (tokenType is! String || tokenType.toLowerCase() != 'bearer') {
      throw const AuthApiException('Respons autentikasi tidak valid.');
    }
    if (token is! String || !RegExp(r'^[a-f0-9]{64}$').hasMatch(token)) {
      throw const AuthApiException('Respons autentikasi tidak valid.');
    }
    if (expiresAtValue is! String) {
      throw const AuthApiException('Respons autentikasi tidak valid.');
    }

    final expiresAt = DateTime.tryParse(expiresAtValue);
    if (expiresAt == null) {
      throw const AuthApiException('Respons autentikasi tidak valid.');
    }

    final session = AuthSession(
      user: _parseUser(userData),
      accessToken: token,
      expiresAt: expiresAt,
    );

    try {
      _tokenStorage.write(token);
    } on Object {
      throw const AuthApiException(
        'Sesi tidak dapat disimpan. Silakan coba lagi.',
      );
    }

    return session;
  }

  @override
  Future<RegistrationReceipt> register({
    required String displayName,
    required String username,
    required String password,
  }) async {
    final response = await _request(
      method: 'POST',
      path: '/api/auth/register',
      body: {
        'display_name': displayName,
        'username': username,
        'password': password,
      },
      expectedStatus: 201,
    );
    final user = _map(_map(response['data'])['user']);
    final registeredName = user['display_name'];
    if (registeredName is! String || registeredName.isEmpty) {
      throw const AuthApiException('Respons registrasi tidak valid.');
    }
    final message = response['message'];

    return RegistrationReceipt(
      displayName: registeredName,
      message: message is String ? message : 'Registrasi berhasil.',
    );
  }

  @override
  Future<AuthUser> currentUser() async {
    final token = accessToken;
    if (token == null || token.isEmpty) {
      throw const AuthApiException('Sesi tidak ditemukan.');
    }

    final response = await _request(
      method: 'GET',
      path: '/api/auth/me',
      bearerToken: token,
    );
    return _parseUser(_map(_map(response['data'])['user']));
  }

  @override
  Future<void> logout() async {
    final token = accessToken;
    if (token == null || token.isEmpty) {
      _tokenStorage.clear();
      return;
    }

    try {
      await _request(
        method: 'POST',
        path: '/api/auth/logout',
        bearerToken: token,
      );
    } finally {
      _tokenStorage.clear();
    }
  }

  Future<Map<String, Object?>> _request({
    required String method,
    required String path,
    Map<String, Object?>? body,
    String? bearerToken,
    int expectedStatus = 200,
  }) async {
    ApiTransportResponse transportResponse;
    try {
      transportResponse = await _transport
          .send(
            uri: _baseUri.resolve(path),
            method: method,
            body: body,
            bearerToken: bearerToken,
          )
          .timeout(const Duration(seconds: 25));
    } on AuthApiException {
      rethrow;
    } on Object {
      throw const AuthApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.',
      );
    }

    final response = _decodeResponse(transportResponse.body);
    if (transportResponse.statusCode != expectedStatus ||
        response['success'] != true) {
      final status = transportResponse.statusCode;
      final serverMessage = response['message'];
      final message = status >= 500
          ? 'Terjadi kesalahan pada server. Coba lagi nanti.'
          : serverMessage is String && serverMessage.isNotEmpty
          ? serverMessage
          : 'Permintaan tidak dapat diproses.';
      throw AuthApiException(message, statusCode: status);
    }
    return response;
  }

  Map<String, Object?> _decodeResponse(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return Map<String, Object?>.from(decoded);
      }
    } on FormatException {
      throw const AuthApiException('Respons server tidak dapat dibaca.');
    }
    throw const AuthApiException('Respons server tidak valid.');
  }

  Map<String, Object?> _data(Map<String, Object?> response) =>
      _map(response['data']);

  Map<String, Object?> _map(Object? value) {
    if (value is Map<String, dynamic>) {
      return Map<String, Object?>.from(value);
    }
    throw const AuthApiException('Respons server tidak valid.');
  }

  AuthUser _parseUser(Map<String, Object?> data) {
    final id = data['id'];
    final username = data['username'];
    final displayName = data['display_name'];
    final rolesValue = data['roles'];
    final avatarPath = data['avatar_path'];
    if (id is! int || username is! String || displayName is! String) {
      throw const AuthApiException('Respons pengguna tidak valid.');
    }
    if (rolesValue is! List || rolesValue.isEmpty) {
      throw const AuthApiException('Akun belum memiliki hak akses.');
    }
    final roles = rolesValue.whereType<String>().toList(growable: false);
    if (roles.length != rolesValue.length ||
        !roles.any((role) => role == 'learner' || role == 'admin')) {
      throw const AuthApiException('Akun belum memiliki hak akses.');
    }
    return AuthUser(
      id: id,
      username: username,
      displayName: displayName,
      avatarPath: avatarPath is String ? avatarPath : null,
      roles: roles,
    );
  }
}
