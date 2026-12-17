import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/auth/api_transport.dart';
import 'package:isyaratqu_frontend/app/learning/learning_api.dart';

void main() {
  test('loads category and material responses from the API contract', () async {
    final transport = _LearningApiTransport();
    final api = LearningApiClient(
      accessToken: () => List.filled(64, 'a').join(),
      baseUri: Uri.parse('http://localhost:8000'),
      transport: transport,
    );

    final categories = await api.getCategories();
    final materials = await api.getMaterials(7);
    final detail = await api.getMaterialDetail(11);
    final streamUri = await api.getMediaStreamUri(detail.media.single);
    final progress = await api.getMaterialProgress(11);
    final learningProgress = await api.getLearningProgress();
    final materialProgress = await api.getMaterialProgressList();
    final quizAttempts = await api.getQuizAttempts();
    final practiceSessions = await api.getPracticeSessions();

    expect(categories.single.slug, 'huruf-hijaiyah');
    expect(materials.single.arabicText, 'ب');
    expect(detail.media.single.filePath, '/api/material-media/file?id=19');
    expect(detail.references.single.sourceTitle, 'Pedoman resmi');
    expect(detail.references.single.pageNumber, '12');
    expect(progress, 'not_started');
    expect(learningProgress.totalMaterials, 4);
    expect(learningProgress.completedMaterials, 2);
    expect(learningProgress.recentMaterials.single.materialId, 11);
    expect(materialProgress.single.progressStatus, 'completed');
    expect(quizAttempts.single.attemptNumber, 2);
    expect(quizAttempts.single.correctAnswers, 4);
    expect(practiceSessions.single.assessmentStatus, 'not_assessed');
    expect(streamUri.path, '/api/material-media/stream');
    expect(streamUri.queryParameters['signature'], isNotEmpty);
    expect(transport.requests, hasLength(9));
    expect(
      transport.requests.every(
        (request) => request.bearerToken == List.filled(64, 'a').join(),
      ),
      isTrue,
    );
    expect(transport.requests[1].uri.queryParameters, {'category_id': '7'});
    expect(transport.requests[2].uri.queryParameters, {'id': '11'});
  });

  test(
    'records opened and completed progress through the contracted endpoints',
    () async {
      final transport = _LearningApiTransport();
      final api = LearningApiClient(
        accessToken: () => List.filled(64, 'b').join(),
        baseUri: Uri.parse('http://localhost:8000'),
        transport: transport,
      );

      await api.markMaterialOpened(11);
      await api.markMaterialCompleted(11);

      expect(transport.requests.map((request) => request.uri.path), [
        '/api/learning/material-progress/open',
        '/api/learning/material-progress/complete',
      ]);
      expect(transport.requests.first.method, 'POST');
      expect(transport.requests.first.body, {'material_id': 11});
      expect(transport.requests.last.body, {'material_id': 11});
    },
  );

  test('requires an authenticated learner token', () async {
    final api = LearningApiClient(
      accessToken: () => null,
      baseUri: Uri.parse('http://localhost:8000'),
      transport: _LearningApiTransport(),
    );

    await expectLater(
      api.getCategories(),
      throwsA(
        isA<LearningApiException>().having(
          (error) => error.statusCode,
          'statusCode',
          401,
        ),
      ),
    );
  });

  test('starts and ends camera sessions through the API contract', () async {
    final transport = _LearningApiTransport();
    final api = LearningApiClient(
      accessToken: () => 'learner-token',
      baseUri: Uri.parse('http://localhost:8000'),
      transport: transport,
    );

    final session = await api.startPracticeSession(11);
    await api.endPracticeSession(session.id);

    expect(session.id, 41);
    expect(session.assessmentStatus, 'not_assessed');
    expect(transport.requests[0].uri.path, '/api/practice-sessions');
    expect(transport.requests[0].method, 'POST');
    expect(transport.requests[0].body, {
      'material_id': 11,
      'practice_type': 'camera',
    });
    expect(transport.requests[1].uri.path, '/api/practice-sessions/end');
    expect(transport.requests[1].body, {'session_id': 41});
  });

  test(
    'uses learner quiz and attempt endpoints without client-side scoring',
    () async {
      final transport = _LearningApiTransport();
      final api = LearningApiClient(
        accessToken: () => 'learner-token',
        baseUri: Uri.parse('http://localhost:8000'),
        transport: transport,
      );

      final quizzes = await api.getQuizzes(categoryId: 7);
      final attempt = await api.startQuizAttempt(9);
      await api.saveQuizAnswer(
        attemptId: 41,
        questionId: 81,
        selectedOptionId: 811,
      );
      await api.submitQuizAttempt(41);
      final result = await api.getQuizAttemptDetail(41);
      await api.abandonQuizAttempt(42);

      expect(quizzes.single.id, 9);
      expect(quizzes.single.questionCount, 1);
      expect(attempt.attempt.status, 'in_progress');
      expect(attempt.questions.single.options.first.isCorrect, isNull);
      expect(result.attempt.status, 'completed');
      expect(result.questions.single.options.first.isCorrect, isTrue);
      expect(transport.requests.map((request) => request.uri.path), [
        '/api/quizzes',
        '/api/quiz-attempts',
        '/api/quiz-attempts/answer',
        '/api/quiz-attempts/submit',
        '/api/quiz-attempts',
        '/api/quiz-attempts/abandon',
      ]);
      expect(transport.requests.first.uri.queryParameters, {
        'category_id': '7',
      });
      expect(transport.requests[1].body, {'quiz_id': 9});
      expect(transport.requests[2].body, {
        'attempt_id': 41,
        'question_id': 81,
        'selected_option_id': 811,
      });
      expect(transport.requests[3].body, {'attempt_id': 41});
      expect(transport.requests[4].uri.queryParameters, {'id': '41'});
      expect(transport.requests[5].body, {'attempt_id': 42});
    },
  );
}

class _LearningApiTransport implements ApiTransport {
  final requests = <_RecordedRequest>[];

  @override
  Future<ApiTransportResponse> send({
    required Uri uri,
    required String method,
    Map<String, Object?>? body,
    String? bearerToken,
  }) async {
    requests.add(
      _RecordedRequest(
        uri: uri,
        method: method,
        body: body,
        bearerToken: bearerToken,
      ),
    );
    final response = switch (uri.path) {
      '/api/categories' => {
        'categories': [
          {
            'id': 7,
            'parent_id': null,
            'name': 'Huruf Hijaiyah',
            'slug': 'huruf-hijaiyah',
            'description': null,
            'display_order': 1,
            'published_material_count': 32,
          },
        ],
        'total': 1,
      },
      '/api/materials' when uri.queryParameters.containsKey('category_id') => {
        'materials': [_materialJson(id: 11)],
        'total': 1,
      },
      '/api/materials' => {
        'material': _materialJson(id: 11),
        'media': [
          {
            'id': 19,
            'material_id': 11,
            'media_type': 'image',
            'caption': 'Contoh isyarat',
            'alt_text': 'Tangan untuk contoh materi',
            'display_order': 1,
            'is_primary': true,
          },
        ],
        'references': [
          {
            'id': 3,
            'material_id': 11,
            'source_title': 'Pedoman resmi',
            'institution': 'LPMQ',
            'publication_year': 2022,
            'page_number': '12',
            'notes': 'Contoh catatan sumber',
          },
        ],
      },
      '/api/material-media/stream-ticket' => {
        'file_path': '/api/material-media/stream?id=19&user_id=3&admin=0&expires=9999999999&signature=fixture',
        'expires_at': 9999999999,
      },
      '/api/learning/material-progress'
          when uri.queryParameters.containsKey('material_id') =>
        {
          'materials': [
            {'material_id': 11, 'progress_status': 'not_started'},
          ],
          'total': 1,
        },
      '/api/learning/material-progress' => {
        'materials': [
          {
            'material_id': 11,
            'title': 'Huruf Ba',
            'progress_status': 'completed',
            'publication_status': 'published',
            'first_opened_at': '2026-12-15 10:00:00',
            'completed_at': '2026-12-16 10:00:00',
            'updated_at': '2026-12-16 10:00:00',
          },
        ],
        'total': 1,
      },
      '/api/quizzes' => {
        'quizzes': [
          {
            'quiz_id': 9,
            'category_id': 7,
            'category_name': 'Huruf Hijaiyah',
            'title': 'Kuis Huruf Terbit',
            'description': 'Kuis dari kontrak API.',
            'quiz_version_id': 4,
            'version_number': 1,
            'published_at': '2026-12-16 10:00:00',
            'question_count': 1,
          },
        ],
        'total': 1,
      },
      '/api/quiz-attempts' when uri.queryParameters.containsKey('id') =>
        _attemptContent(completed: true),
      '/api/quiz-attempts' when method == 'POST' => _attemptContent(
        completed: false,
      ),
      '/api/quiz-attempts' => {
        'attempts': [
          {
            'attempt_id': 72,
            'quiz_title': 'Kuis Huruf',
            'attempt_number': 2,
            'attempt_status': 'completed',
            'total_questions': 5,
            'correct_answers': 4,
            'score': 80,
            'started_at': '2026-12-16 10:00:00',
            'completed_at': '2026-12-16 10:05:00',
          },
        ],
        'total': 1,
      },
      '/api/quiz-attempts/answer' => {
        'attempt_id': 41,
        'question_id': 81,
        'answer_saved': true,
      },
      '/api/quiz-attempts/submit' => _attemptContent(completed: true),
      '/api/quiz-attempts/abandon' => {
        'attempt_id': 42,
        'attempt_status': 'abandoned',
      },
      '/api/practice-sessions' when method == 'GET' => {
        'sessions': [
          {
            'session_id': 41,
            'material_id': 11,
            'material_title': 'Huruf Ba',
            'practice_type': 'camera',
            'assessment_status': 'not_assessed',
            'started_at': '2026-12-16 10:00:00',
            'ended_at': '2026-12-16 10:03:00',
            'duration_seconds': 180,
          },
        ],
        'total': 1,
      },
      '/api/learning/progress' => {
        'materials': {
          'total': 4,
          'completed': 2,
          'in_progress': 1,
          'not_started': 1,
          'recent': [
            {
              'material_id': 11,
              'title': 'Huruf Ba',
              'progress_status': 'in_progress',
              'first_opened_at': '2026-12-15 10:00:00',
              'completed_at': null,
              'updated_at': '2026-12-15 10:00:00',
              'publication_status': 'published',
            },
          ],
        },
        'quizzes': {
          'total_attempts': 0,
          'completed_attempts': 0,
          'average_score': null,
          'recent': [],
        },
        'practice': {
          'total_sessions': 0,
          'completed_sessions': 0,
          'total_duration_seconds': 0,
          'recent': [],
        },
      },
      '/api/practice-sessions' => {
        'session': {
          'session_id': 41,
          'material_id': 11,
          'material_title': 'Huruf Ba',
          'practice_type': 'camera',
          'assessment_status': 'not_assessed',
          'started_at': '2026-12-16 10:00:00',
          'ended_at': null,
          'duration_seconds': null,
        },
      },
      '/api/practice-sessions/end' => {
        'session': {'session_id': 41},
      },
      _ => <String, Object?>{},
    };
    return ApiTransportResponse(
      statusCode: 200,
      body: jsonEncode({'success': true, 'message': 'OK', 'data': response}),
    );
  }
}

Map<String, Object?> _materialJson({required int id}) => {
  'id': id,
  'category_id': 7,
  'title': 'Huruf Ba',
  'arabic_text': 'ب',
  'description': 'Deskripsi',
  'instruction': 'Petunjuk',
  'display_order': 2,
  'publication_status': 'published',
};

Map<String, Object?> _attemptContent({required bool completed}) => {
  'attempt': {
    'attempt_id': 41,
    'quiz_id': 9,
    'quiz_title': 'Kuis Huruf Terbit',
    'quiz_version_id': 4,
    'version_number': 1,
    'attempt_number': 1,
    'attempt_status': completed ? 'completed' : 'in_progress',
    'total_questions': 1,
    if (completed) 'correct_answers': 1,
    if (completed) 'score': 100,
    if (completed) 'started_at': '2026-12-16 10:00:00',
    if (completed) 'completed_at': '2026-12-16 10:02:00',
  },
  'questions': [
    {
      'id': 81,
      'material_id': 11,
      'question_text': 'Manakah pilihan yang sesuai?',
      'media': null,
      'display_order': 1,
      if (completed) 'selected_option_id': 811,
      if (completed) 'is_correct': true,
      if (completed) 'explanation': 'Pembahasan terbit.',
      'options': [
        {
          'id': 811,
          'question_id': 81,
          'option_text': 'Alif',
          'media': null,
          'display_order': 1,
          if (completed) 'is_correct': true,
          if (completed) 'is_selected': true,
        },
        {
          'id': 812,
          'question_id': 81,
          'option_text': 'Ba',
          'media': null,
          'display_order': 2,
          if (completed) 'is_correct': false,
          if (completed) 'is_selected': false,
        },
      ],
    },
  ],
};

class _RecordedRequest {
  const _RecordedRequest({
    required this.uri,
    required this.method,
    required this.body,
    required this.bearerToken,
  });

  final Uri uri;
  final String method;
  final Map<String, Object?>? body;
  final String? bearerToken;
}
