import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/admin_management_api.dart';
import 'package:isyaratqu_frontend/app/auth/api_transport.dart';

class _FakeAdminTransport implements ApiTransport {
  _FakeAdminTransport(this.response);

  ApiTransportResponse response;
  Uri? uri;
  String? method;
  Map<String, Object?>? body;
  String? token;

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
    token = bearerToken;
    return response;
  }
}

void main() {
  test('admin material list uses authenticated admin endpoint', () async {
    final transport = _FakeAdminTransport(
      ApiTransportResponse(
        statusCode: 200,
        body: jsonEncode({
          'success': true,
          'data': {
            'materials': [
              {'id': 3, 'title': 'Huruf Ba'},
            ],
          },
        }),
      ),
    );
    final api = AdminManagementApiClient(
      accessToken: () => 'admin-token',
      transport: transport,
    );

    final result = await api.getMaterials(status: 'draft');

    expect(transport.method, 'GET');
    expect(
      transport.uri,
      Uri.parse(
        'http://127.0.0.1:8000/api/admin/materials?publication_status=draft',
      ),
    );
    expect(transport.token, 'admin-token');
    expect(result.single['title'], 'Huruf Ba');
  });

  test('create material sends payload and parses returned id', () async {
    final transport = _FakeAdminTransport(
      ApiTransportResponse(
        statusCode: 201,
        body: jsonEncode({
          'success': true,
          'data': {
            'material': {'id': 42, 'title': 'Huruf Alif'},
          },
        }),
      ),
    );
    final api = AdminManagementApiClient(
      accessToken: () => 'admin-token',
      transport: transport,
    );

    final result = await api.createMaterial({
      'category_id': 1,
      'title': 'Huruf Alif',
      'display_order': 1,
    });

    expect(transport.method, 'POST');
    expect(
      transport.uri,
      Uri.parse('http://127.0.0.1:8000/api/admin/materials'),
    );
    expect(transport.body?['title'], 'Huruf Alif');
    expect(result['material'], isA<Map<String, Object?>>());
  });

  test('quiz finalization uses the validated final-save endpoint', () async {
    final transport = _FakeAdminTransport(
      const ApiTransportResponse(
        statusCode: 200,
        body: '{"success":true,"data":{"publication_status":"published"}}',
      ),
    );
    final api = AdminManagementApiClient(
      accessToken: () => 'admin-token',
      transport: transport,
    );

    final result = await api.finalizeQuizVersion(31);

    expect(transport.method, 'POST');
    expect(
      transport.uri,
      Uri.parse('http://127.0.0.1:8000/api/admin/quiz-versions/finalize'),
    );
    expect(transport.body, {'quiz_version_id': 31});
    expect(result['publication_status'], 'published');
  });

  test('user progress endpoint includes the selected user id', () async {
    final transport = _FakeAdminTransport(
      const ApiTransportResponse(
        statusCode: 200,
        body: '{"success":true,"data":{"user":{"id":17},"materials":{},"quizzes":{},"practice":{}}}',
      ),
    );
    final api = AdminManagementApiClient(
      accessToken: () => 'admin-token',
      transport: transport,
    );

    final result = await api.getUserProgress(17);

    expect(
      transport.uri,
      Uri.parse('http://127.0.0.1:8000/api/admin/learning/progress?user_id=17'),
    );
    expect(result['user'], isA<Map<String, Object?>>());
  });

  test('missing admin token is rejected before a request is sent', () async {
    final transport = _FakeAdminTransport(
      const ApiTransportResponse(
        statusCode: 200,
        body: '{"success":true,"data":{}}',
      ),
    );
    final api = AdminManagementApiClient(
      accessToken: () => null,
      transport: transport,
    );

    await expectLater(
      api.getUsers(),
      throwsA(isA<AdminManagementApiException>()),
    );
    expect(transport.uri, isNull);
  });

  test(
    'backend error is surfaced instead of replacing it with sample data',
    () async {
      final transport = _FakeAdminTransport(
        const ApiTransportResponse(
          statusCode: 403,
          body: '{"success":false,"message":"Akses ditolak."}',
        ),
      );
      final api = AdminManagementApiClient(
        accessToken: () => 'learner-token',
        transport: transport,
      );

      await expectLater(
        api.getUsers(),
        throwsA(
          isA<AdminManagementApiException>().having(
            (error) => error.message,
            'message',
            'Akses ditolak.',
          ),
        ),
      );
    },
  );

  test('material finalization exposes backend validation fields', () async {
    final transport = _FakeAdminTransport(
      const ApiTransportResponse(
        statusCode: 422,
        body: '{"success":false,"message":"Materi belum lengkap untuk tersedia bagi pelajar.","errors":{"media":"Kenali Harakat memerlukan minimal satu gambar JPG/PNG atau video MP4."}}',
      ),
    );
    final api = AdminManagementApiClient(
      accessToken: () => 'admin-token',
      transport: transport,
    );

    await expectLater(
      api.finalizeMaterial(20),
      throwsA(
        isA<AdminManagementApiException>()
            .having((error) => error.statusCode, 'statusCode', 422)
            .having(
              (error) => error.validationErrors?['media'],
              'media validation error',
              'Kenali Harakat memerlukan minimal satu gambar JPG/PNG atau video MP4.',
            )
            .having(
              (error) => error.message,
              'message',
              contains('Media: Kenali Harakat memerlukan'),
            ),
      ),
    );
  });
}
