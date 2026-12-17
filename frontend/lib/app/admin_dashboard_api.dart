import 'dart:async';
import 'dart:convert';

import 'auth/api_transport.dart';
import 'auth/api_transport_stub.dart'
    if (dart.library.js_interop) 'auth/api_transport_web.dart'
    as browser;

abstract interface class AdminDashboardApi {
  Future<AdminDashboardData> getDashboard();
}

class AdminDashboardData {
  const AdminDashboardData({
    required this.totalMaterials,
    required this.totalQuizzes,
    required this.totalLearners,
    required this.totalPracticeSessions,
    required this.recentMaterials,
  });

  final int totalMaterials;
  final int totalQuizzes;
  final int totalLearners;
  final int totalPracticeSessions;
  final List<AdminRecentMaterial> recentMaterials;
}

class AdminRecentMaterial {
  const AdminRecentMaterial({
    required this.id,
    required this.title,
    required this.categoryName,
    required this.publicationStatus,
    required this.contentVersion,
    required this.updatedAt,
  });

  final int id;
  final String title;
  final String categoryName;
  final String publicationStatus;
  final int contentVersion;
  final String updatedAt;
}

class AdminDashboardApiException implements Exception {
  const AdminDashboardApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AdminDashboardApiClient implements AdminDashboardApi {
  AdminDashboardApiClient({
    required String? Function() accessToken,
    Uri? baseUri,
    ApiTransport? transport,
  }) : _accessToken = accessToken,
       _baseUri = baseUri ?? _defaultBaseUri,
       _transport = transport ?? browser.BrowserApiTransport();

  static final Uri _defaultBaseUri = Uri.parse(
    const String.fromEnvironment(
      'ISYARATQU_API_BASE_URL',
      defaultValue: 'http://127.0.0.1:8000',
    ),
  );

  final String? Function() _accessToken;
  final Uri _baseUri;
  final ApiTransport _transport;

  @override
  Future<AdminDashboardData> getDashboard() async {
    final token = _accessToken();
    if (token == null || token.isEmpty) {
      throw const AdminDashboardApiException(
        'Sesi Admin tidak ditemukan. Silakan masuk kembali.',
      );
    }

    ApiTransportResponse response;
    try {
      response = await _transport
          .send(
            uri: _baseUri.resolve('/api/admin/dashboard'),
            method: 'GET',
            bearerToken: token,
          )
          .timeout(const Duration(seconds: 25));
    } on TimeoutException {
      throw const AdminDashboardApiException(
        'Server terlalu lama merespons. Silakan coba lagi.',
      );
    } on ApiNetworkException {
      throw const AdminDashboardApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.',
      );
    } on Object {
      throw const AdminDashboardApiException(
        'Dashboard belum dapat dimuat. Silakan coba lagi.',
      );
    }

    final payload = _decode(response.body);
    if (response.statusCode != 200 || payload['success'] != true) {
      final message = payload['message'];
      throw AdminDashboardApiException(
        message is String && message.isNotEmpty
            ? message
            : 'Dashboard belum dapat dimuat. Silakan coba lagi.',
      );
    }

    final data = _asMap(payload['data']);
    final summary = _asMap(data['summary']);
    final materialsValue = data['recent_materials'];
    if (materialsValue is! List) {
      throw const AdminDashboardApiException(
        'Data materi terbaru dari server tidak valid.',
      );
    }

    return AdminDashboardData(
      totalMaterials: _asInt(summary['total_materials']),
      totalQuizzes: _asInt(summary['total_quizzes']),
      totalLearners: _asInt(summary['total_learners']),
      totalPracticeSessions: _asInt(summary['total_practice_sessions']),
      recentMaterials: materialsValue
          .map((item) => _parseMaterial(_asMap(item)))
          .toList(growable: false),
    );
  }

  Map<String, Object?> _decode(String body) {
    try {
      final value = jsonDecode(body);
      return _asMap(value);
    } on FormatException {
      throw const AdminDashboardApiException(
        'Respons server tidak dapat dibaca.',
      );
    }
  }

  Map<String, Object?> _asMap(Object? value) {
    if (value is Map<String, dynamic>) {
      return Map<String, Object?>.from(value);
    }
    throw const AdminDashboardApiException(
      'Format data dashboard dari server tidak valid.',
    );
  }

  int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    throw const AdminDashboardApiException(
      'Angka ringkasan dashboard tidak valid.',
    );
  }

  AdminRecentMaterial _parseMaterial(Map<String, Object?> value) {
    final id = _asInt(value['id']);
    final title = value['title'];
    final categoryName = value['category_name'];
    final publicationStatus = value['publication_status'];
    final contentVersion = _asInt(value['content_version']);
    final updatedAt = value['updated_at'];

    if (title is! String ||
        categoryName is! String ||
        publicationStatus is! String ||
        updatedAt is! String) {
      throw const AdminDashboardApiException(
        'Data materi terbaru dari server tidak lengkap.',
      );
    }

    return AdminRecentMaterial(
      id: id,
      title: title,
      categoryName: categoryName,
      publicationStatus: publicationStatus,
      contentVersion: contentVersion,
      updatedAt: updatedAt,
    );
  }
}
