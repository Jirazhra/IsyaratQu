import 'dart:convert';

import 'auth/api_transport.dart';
import 'admin_media_picker.dart';
import 'admin_media_picker_stub.dart'
    if (dart.library.js_interop) 'admin_media_picker_web.dart'
    as media;
import 'media_stream_exception.dart';

typedef AdminJson = Map<String, Object?>;

class AdminManagementApiException implements Exception {
  const AdminManagementApiException(
    this.message, {
    this.statusCode,
    this.validationErrors,
  });

  final String message;
  final int? statusCode;
  final AdminJson? validationErrors;

  @override
  String toString() => message;
}

/// Client endpoint Admin. Seluruh identitas dan hak akses tetap diverifikasi backend.
class AdminManagementApiClient {
  AdminManagementApiClient({
    required String? Function() accessToken,
    Uri? baseUri,
    required ApiTransport transport,
  }) : _accessToken = accessToken,
       _baseUri = baseUri ?? _defaultBaseUri,
       _transport = transport;

  static final Uri _defaultBaseUri = Uri.parse(
    const String.fromEnvironment(
      'ISYARATQU_API_BASE_URL',
      defaultValue: 'http://127.0.0.1:8000',
    ),
  );

  final String? Function() _accessToken;
  final Uri _baseUri;
  final ApiTransport _transport;

  Future<List<AdminJson>> getCategories() async {
    final data = await _request('GET', '/api/admin/categories');
    return _list(data['categories']);
  }

  Future<List<AdminJson>> getMaterials({
    int? categoryId,
    String? status,
  }) async {
    final query = <String, String>{};
    if (categoryId != null) query['category_id'] = '$categoryId';
    if (status != null && status.isNotEmpty && status != 'all') {
      query['publication_status'] = status;
    }
    final data = await _request('GET', _path('/api/admin/materials', query));
    return _list(data['materials']);
  }

  Future<AdminJson> getMaterialDetail(int id) async {
    final data = await _request(
      'GET',
      _path('/api/admin/materials', {'id': '$id'}),
    );
    return data;
  }

  Future<AdminJson> createMaterial(AdminJson payload) =>
      _request('POST', '/api/admin/materials', body: payload);

  Future<AdminJson> updateMaterial(AdminJson payload) =>
      _request('PUT', '/api/admin/materials', body: payload);

  Future<AdminJson> finalizeMaterial(int materialId) => _request(
    'POST',
    '/api/admin/materials/finalize',
    body: {'material_id': materialId},
  );

  Future<AdminJson> setMaterialAvailability(int id, bool available) => _request(
    'PUT',
    '/api/admin/materials/availability',
    body: {'material_id': id, 'available': available},
  );

  Uri materialMediaUri(int mediaId) =>
      _baseUri.resolve('/api/material-media/file?id=$mediaId');

  Future<Uri> materialMediaStreamUri(int mediaId) async {
    try {
      final data = await _request(
        'POST',
        '/api/material-media/stream-ticket',
        body: {'media_id': mediaId},
      );
      final path = data['file_path'];
      if (path is! String || !path.startsWith('/api/material-media/stream?')) {
        throw const MediaStreamException(null);
      }
      return _baseUri.resolve(path);
    } on AdminManagementApiException catch (error) {
      throw MediaStreamException(error.statusCode);
    }
  }

  Future<List<AdminJson>> getMaterialMedia(int materialId) async {
    final data = await _request(
      'GET',
      _path('/api/admin/material-media', {'material_id': '$materialId'}),
    );
    return _list(data['media']);
  }

  Future<AdminJson> updateMaterialMedia(AdminJson payload) =>
      _request('PUT', '/api/admin/material-media', body: payload);

  Future<AdminJson> uploadMaterialMedia({
    required int materialId,
    required AdminPickedFile file,
    String? caption,
    String? altText,
    int displayOrder = 1,
    bool isPrimary = false,
  }) async {
    final token = _requireToken();
    late final ApiTransportResponse response;
    try {
      response = await media.uploadAdminMedia(
        uri: _baseUri.resolve('/api/admin/material-media'),
        bearerToken: token,
        materialId: materialId,
        file: file,
        caption: caption,
        altText: altText,
        displayOrder: displayOrder,
        isPrimary: isPrimary,
      );
    } on ApiNetworkException {
      throw const AdminManagementApiException(
        'Server tidak dapat dijangkau. Periksa koneksi backend lalu coba lagi.',
      );
    }
    return _decodeResponse(response);
  }

  Future<List<AdminJson>> getMaterialReferences(int materialId) async {
    final data = await _request(
      'GET',
      _path('/api/admin/material-references', {'material_id': '$materialId'}),
    );
    return _list(data['references']);
  }

  Future<AdminJson> createMaterialReference(AdminJson payload) =>
      _request('POST', '/api/admin/material-references', body: payload);

  Future<AdminJson> updateMaterialReference(AdminJson payload) =>
      _request('PUT', '/api/admin/material-references', body: payload);

  Future<List<AdminJson>> getQuizzes() async {
    final data = await _request('GET', '/api/admin/quizzes');
    return _list(data['quizzes']);
  }

  Future<AdminJson> getQuizDetail(int id) async {
    final data = await _request(
      'GET',
      _path('/api/admin/quizzes', {'id': '$id'}),
    );
    return data;
  }

  Future<AdminJson> createQuiz(AdminJson payload) =>
      _request('POST', '/api/admin/quizzes', body: payload);

  Future<AdminJson> updateQuiz(AdminJson payload) =>
      _request('PUT', '/api/admin/quizzes', body: payload);

  Future<AdminJson> createQuizVersion(AdminJson payload) =>
      _request('POST', '/api/admin/quiz-versions', body: payload);

  Future<AdminJson> createQuestion(AdminJson payload) =>
      _request('POST', '/api/admin/questions', body: payload);

  Future<AdminJson> updateQuestion(AdminJson payload) =>
      _request('PUT', '/api/admin/questions', body: payload);

  Future<AdminJson> deleteQuestion(int questionId) => _request(
    'DELETE',
    '/api/admin/questions',
    body: {'question_id': questionId},
  );

  Future<AdminJson> finalizeQuizVersion(int versionId) => _request(
    'POST',
    '/api/admin/quiz-versions/finalize',
    body: {'quiz_version_id': versionId},
  );

  Future<List<AdminJson>> getUsers() async {
    final data = await _request('GET', '/api/admin/users');
    return _list(data['users']);
  }

  Future<AdminJson> getUserProgress(int userId) => _request(
    'GET',
    _path('/api/admin/learning/progress', {'user_id': '$userId'}),
  );

  String? get accessToken => _accessToken();

  Future<AdminPickedFile?> pickMediaFile() => media.pickAdminMedia();

  String _requireToken() {
    final token = _accessToken();
    if (token == null || token.isEmpty) {
      throw const AdminManagementApiException(
        'Sesi Admin tidak ditemukan. Silakan masuk kembali.',
      );
    }
    return token;
  }

  Future<AdminJson> _request(
    String method,
    String path, {
    AdminJson? body,
  }) async {
    final token = _requireToken();
    ApiTransportResponse response;
    try {
      response = await _transport
          .send(
            uri: _baseUri.resolve(path),
            method: method,
            body: body,
            bearerToken: token,
          )
          .timeout(const Duration(seconds: 25));
    } on ApiNetworkException {
      throw const AdminManagementApiException(
        'Tidak dapat terhubung ke server. Periksa backend lalu coba lagi.',
      );
    } on Object {
      throw const AdminManagementApiException(
        'Permintaan belum berhasil. Silakan coba lagi.',
      );
    }
    return _decodeResponse(response);
  }

  AdminJson _decodeResponse(ApiTransportResponse response) {
    AdminJson payload;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException();
      }
      payload = Map<String, Object?>.from(decoded);
    } on FormatException {
      throw const AdminManagementApiException(
        'Respons server tidak dapat dibaca. Periksa konfigurasi PHP dan log backend.',
      );
    }

    final status = response.statusCode;
    if (status < 200 || status >= 300 || payload['success'] != true) {
      final message = status == 401
          ? 'Sesi Admin telah berakhir. Silakan masuk kembali.'
          : payload['message'];
      final validationErrors = _errorMap(payload['errors']);
      final details = _formatValidationErrors(validationErrors);
      final baseMessage = message is String && message.isNotEmpty
          ? message
          : 'Permintaan tidak dapat diproses.';
      throw AdminManagementApiException(
        details.isEmpty ? baseMessage : '$baseMessage\n$details',
        statusCode: status,
        validationErrors: validationErrors,
      );
    }
    return _asMap(payload['data']);
  }

  AdminJson? _errorMap(Object? value) {
    if (value is! Map) return null;
    return value.map<String, Object?>(
      (key, message) => MapEntry(key.toString(), message),
    );
  }

  String _formatValidationErrors(AdminJson? errors) {
    if (errors == null || errors.isEmpty) return '';
    const fieldLabels = {
      'arabic_text': 'Tulisan Arab',
      'category_id': 'Kategori',
      'description': 'Deskripsi',
      'instruction': 'Petunjuk belajar',
      'media': 'Media',
      'references': 'Referensi',
      'title': 'Judul',
    };

    return errors.entries
        .map((entry) {
          final value = entry.value;
          final messages = value is Iterable
              ? value.whereType<String>().toList()
              : value is String
              ? [value]
              : <String>[];
          if (messages.isEmpty) return '';
          final label = fieldLabels[entry.key] ?? entry.key;
          return '$label: ${messages.join(' ')}';
        })
        .where((line) => line.isNotEmpty)
        .join('\n');
  }

  AdminJson _asMap(Object? value) {
    if (value is Map<String, dynamic>) {
      return Map<String, Object?>.from(value);
    }
    throw const AdminManagementApiException(
      'Format data dari server tidak sesuai.',
    );
  }

  List<AdminJson> _list(Object? value) {
    if (value is! List) {
      throw const AdminManagementApiException(
        'Daftar data dari server tidak valid.',
      );
    }
    return value.map(_asMap).toList(growable: false);
  }

  String _path(String path, Map<String, String> query) {
    if (query.isEmpty) return path;
    final encoded = query.entries
        .map(
          (entry) =>
              '${Uri.encodeQueryComponent(entry.key)}=${Uri.encodeQueryComponent(entry.value)}',
        )
        .join('&');
    return '$path?$encoded';
  }
}
