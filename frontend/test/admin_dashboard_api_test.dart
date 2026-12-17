import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/admin_dashboard_api.dart';
import 'package:isyaratqu_frontend/app/auth/api_transport.dart';

class _FakeTransport implements ApiTransport {
  _FakeTransport(this.response);

  final ApiTransportResponse response;
  Uri? uri;
  String? method;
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
    this.bearerToken = bearerToken;
    return response;
  }
}

void main() {
  test('dashboard request reads summary and recent materials', () async {
    final token = List.filled(64, 'b').join();
    final transport = _FakeTransport(
      ApiTransportResponse(
        statusCode: 200,
        body: jsonEncode({
          'success': true,
          'data': {
            'summary': {
              'total_materials': 24,
              'total_quizzes': 12,
              'total_learners': 128,
              'total_practice_sessions': 356,
            },
            'recent_materials': [
              {
                'id': 24,
                'title': 'Pengenalan Huruf Ba',
                'category_name': 'Tahap 1',
                'publication_status': 'draft',
                'content_version': 2,
                'updated_at': '2026-12-16 10:00:00',
              },
            ],
          },
        }),
      ),
    );
    final api = AdminDashboardApiClient(
      accessToken: () => token,
      baseUri: Uri.parse('http://localhost:8000'),
      transport: transport,
    );

    final dashboard = await api.getDashboard();

    expect(
      transport.uri,
      Uri.parse('http://localhost:8000/api/admin/dashboard'),
    );
    expect(transport.method, 'GET');
    expect(transport.bearerToken, token);
    expect(dashboard.totalMaterials, 24);
    expect(dashboard.totalQuizzes, 12);
    expect(dashboard.totalLearners, 128);
    expect(dashboard.totalPracticeSessions, 356);
    expect(dashboard.recentMaterials.single.id, 24);
    expect(dashboard.recentMaterials.single.publicationStatus, 'draft');
  });

  test('dashboard requires an authenticated admin session token', () async {
    final transport = _FakeTransport(
      const ApiTransportResponse(statusCode: 200, body: '{}'),
    );
    final api = AdminDashboardApiClient(
      accessToken: () => null,
      transport: transport,
    );

    await expectLater(
      api.getDashboard(),
      throwsA(isA<AdminDashboardApiException>()),
    );
    expect(transport.uri, isNull);
  });

  test(
    'dashboard surfaces backend errors instead of fake statistics',
    () async {
      final transport = _FakeTransport(
        const ApiTransportResponse(
          statusCode: 503,
          body: '{"success":false,"message":"Layanan sedang tidak tersedia."}',
        ),
      );
      final api = AdminDashboardApiClient(
        accessToken: () => 'valid-token',
        transport: transport,
      );

      await expectLater(
        api.getDashboard(),
        throwsA(
          isA<AdminDashboardApiException>().having(
            (error) => error.message,
            'message',
            'Layanan sedang tidak tersedia.',
          ),
        ),
      );
    },
  );
}
