import 'dart:async';
import 'dart:convert';

import '../auth/api_transport.dart';
import '../auth/api_transport_stub.dart'
    if (dart.library.js_interop) '../auth/api_transport_web.dart'
    as browser;
import '../media_stream_exception.dart';

class LearningCategory {
  const LearningCategory({
    required this.id,
    required this.name,
    required this.slug,
    required this.displayOrder,
    required this.publishedMaterialCount,
    this.parentId,
    this.description,
  });

  final int id;
  final int? parentId;
  final String name;
  final String slug;
  final String? description;
  final int displayOrder;
  final int publishedMaterialCount;

  factory LearningCategory.fromJson(Map<String, Object?> json) {
    return LearningCategory(
      id: _requiredInt(json['id'], 'ID kategori'),
      parentId: _optionalInt(json['parent_id']),
      name: _requiredString(json['name'], 'Nama kategori'),
      slug: _requiredString(json['slug'], 'Slug kategori'),
      description: json['description'] is String
          ? json['description']! as String
          : null,
      displayOrder: _requiredInt(json['display_order'], 'Urutan kategori'),
      publishedMaterialCount: _requiredInt(
        json['published_material_count'],
        'Jumlah materi terbit',
      ),
    );
  }
}

class LearningMaterial {
  const LearningMaterial({
    required this.id,
    required this.categoryId,
    required this.title,
    required this.displayOrder,
    this.arabicText,
    this.description,
    this.instruction,
  });

  final int id;
  final int categoryId;
  final String title;
  final String? arabicText;
  final String? description;
  final String? instruction;
  final int displayOrder;

  factory LearningMaterial.fromJson(Map<String, Object?> json) {
    return LearningMaterial(
      id: _requiredInt(json['id'], 'ID materi'),
      categoryId: _requiredInt(json['category_id'], 'ID kategori materi'),
      title: _requiredString(json['title'], 'Judul materi'),
      arabicText: json['arabic_text'] is String
          ? json['arabic_text']! as String
          : null,
      description: json['description'] is String
          ? json['description']! as String
          : null,
      instruction: json['instruction'] is String
          ? json['instruction']! as String
          : null,
      displayOrder: _requiredInt(json['display_order'], 'Urutan materi'),
    );
  }
}

class LearningMedia {
  const LearningMedia({
    required this.id,
    required this.filePath,
    required this.mediaType,
    this.caption,
    this.altText,
    this.isPrimary = false,
  });

  final int id;
  final String filePath;
  final String mediaType;
  final String? caption;
  final String? altText;
  final bool isPrimary;

  factory LearningMedia.fromJson(Map<String, Object?> json) {
    final id = _requiredInt(json['id'], 'ID media');
    return LearningMedia(
      id: id,
      filePath: '/api/material-media/file?id=$id',
      mediaType: _requiredString(json['media_type'], 'Jenis media'),
      caption: json['caption'] is String ? json['caption']! as String : null,
      altText: json['alt_text'] is String ? json['alt_text']! as String : null,
      isPrimary: json['is_primary'] == true || json['is_primary'] == 1,
    );
  }
}

class LearningMaterialDetail {
  const LearningMaterialDetail({
    required this.material,
    required this.media,
    this.references = const [],
  });

  final LearningMaterial material;
  final List<LearningMedia> media;
  final List<LearningReference> references;

  factory LearningMaterialDetail.fromJson(Map<String, Object?> json) {
    final material = _map(json['material']);
    final mediaValue = json['media'];
    if (mediaValue is! List) {
      throw const LearningApiException('Respons media materi tidak valid.');
    }
    final referencesValue = json['references'];
    if (referencesValue is! List) {
      throw const LearningApiException('Respons sumber materi tidak valid.');
    }
    return LearningMaterialDetail(
      material: LearningMaterial.fromJson(material),
      media: mediaValue
          .map((value) => LearningMedia.fromJson(_map(value)))
          .toList(),
      references: referencesValue
          .map((value) => LearningReference.fromJson(_map(value)))
          .toList(),
    );
  }
}

class LearningReference {
  const LearningReference({
    required this.sourceTitle,
    this.institution,
    this.publicationYear,
    this.pageNumber,
    this.notes,
  });

  final String sourceTitle;
  final String? institution;
  final int? publicationYear;
  final String? pageNumber;
  final String? notes;

  factory LearningReference.fromJson(Map<String, Object?> json) {
    return LearningReference(
      sourceTitle: _requiredString(json['source_title'], 'Judul sumber'),
      institution: _optionalString(json['institution']),
      publicationYear: _optionalInt(json['publication_year']),
      pageNumber: _optionalString(json['page_number']),
      notes: _optionalString(json['notes']),
    );
  }
}

class LearningRecentMaterial {
  const LearningRecentMaterial({
    required this.materialId,
    required this.title,
    required this.progressStatus,
    required this.publicationStatus,
    this.firstOpenedAt,
    this.completedAt,
    this.updatedAt,
  });

  final int materialId;
  final String title;
  final String progressStatus;
  final String publicationStatus;
  final String? firstOpenedAt;
  final String? completedAt;
  final String? updatedAt;

  factory LearningRecentMaterial.fromJson(Map<String, Object?> json) {
    return LearningRecentMaterial(
      materialId: _requiredInt(json['material_id'], 'ID materi terbaru'),
      title: _requiredString(json['title'], 'Judul materi terbaru'),
      progressStatus: _requiredString(
        json['progress_status'],
        'Status progres materi',
      ),
      publicationStatus: _requiredString(
        json['publication_status'],
        'Status publikasi materi',
      ),
      firstOpenedAt: _optionalString(json['first_opened_at']),
      completedAt: _optionalString(json['completed_at']),
      updatedAt: _optionalString(json['updated_at']),
    );
  }
}

class LearningMaterialProgress {
  const LearningMaterialProgress({
    required this.materialId,
    required this.title,
    required this.progressStatus,
    required this.publicationStatus,
    this.firstOpenedAt,
    this.completedAt,
    this.updatedAt,
  });

  final int materialId;
  final String title;
  final String progressStatus;
  final String publicationStatus;
  final String? firstOpenedAt;
  final String? completedAt;
  final String? updatedAt;

  factory LearningMaterialProgress.fromJson(Map<String, Object?> json) {
    return LearningMaterialProgress(
      materialId: _requiredInt(json['material_id'], 'ID materi'),
      title: _requiredString(json['title'], 'Judul materi'),
      progressStatus: _requiredString(
        json['progress_status'],
        'Status progres materi',
      ),
      publicationStatus: _requiredString(
        json['publication_status'],
        'Status publikasi materi',
      ),
      firstOpenedAt: _optionalString(json['first_opened_at']),
      completedAt: _optionalString(json['completed_at']),
      updatedAt: _optionalString(json['updated_at']),
    );
  }
}

class QuizAttemptSummary {
  const QuizAttemptSummary({
    required this.attemptId,
    required this.quizTitle,
    required this.attemptNumber,
    required this.status,
    required this.totalQuestions,
    required this.correctAnswers,
    required this.startedAt,
    this.score,
    this.completedAt,
  });

  final int attemptId;
  final String quizTitle;
  final int attemptNumber;
  final String status;
  final int totalQuestions;
  final int correctAnswers;
  final String startedAt;
  final String? completedAt;
  final double? score;

  factory QuizAttemptSummary.fromJson(Map<String, Object?> json) {
    return QuizAttemptSummary(
      attemptId: _requiredInt(json['attempt_id'], 'ID percobaan'),
      quizTitle: _requiredString(json['quiz_title'], 'Judul kuis'),
      attemptNumber: _requiredInt(json['attempt_number'], 'Nomor percobaan'),
      status: _requiredString(json['attempt_status'], 'Status percobaan'),
      totalQuestions: _requiredInt(json['total_questions'], 'Jumlah soal'),
      correctAnswers: _requiredInt(json['correct_answers'], 'Jawaban benar'),
      startedAt: _requiredString(json['started_at'], 'Waktu mulai'),
      completedAt: _optionalString(json['completed_at']),
      score: _optionalDouble(json['score']),
    );
  }
}

class LearnerQuiz {
  const LearnerQuiz({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.title,
    required this.questionCount,
    this.description,
  });

  final int id;
  final int categoryId;
  final String categoryName;
  final String title;
  final String? description;
  final int questionCount;

  factory LearnerQuiz.fromJson(Map<String, Object?> json) => LearnerQuiz(
    id: _requiredInt(json['quiz_id'], 'ID kuis'),
    categoryId: _requiredInt(json['category_id'], 'ID kategori kuis'),
    categoryName: _requiredString(json['category_name'], 'Kategori kuis'),
    title: _requiredString(json['title'], 'Judul kuis'),
    description: _optionalString(json['description']),
    questionCount: _requiredInt(json['question_count'], 'Jumlah soal'),
  );
}

class QuizMedia {
  const QuizMedia({required this.id, this.caption, this.altText});

  final int id;
  final String? caption;
  final String? altText;

  String get filePath => '/api/material-media/file?id=$id';

  factory QuizMedia.fromJson(Map<String, Object?> json) => QuizMedia(
    id: _requiredInt(json['id'], 'ID media kuis'),
    caption: _optionalString(json['caption']),
    altText: _optionalString(json['alt_text']),
  );
}

class QuizOption {
  const QuizOption({
    required this.id,
    required this.displayOrder,
    this.text,
    this.media,
    this.isSelected = false,
    this.isCorrect,
  });

  final int id;
  final int displayOrder;
  final String? text;
  final QuizMedia? media;
  final bool isSelected;
  final bool? isCorrect;

  factory QuizOption.fromJson(Map<String, Object?> json) => QuizOption(
    id: _requiredInt(json['id'], 'ID pilihan'),
    displayOrder: _requiredInt(json['display_order'], 'Urutan pilihan'),
    text: _optionalString(json['option_text']),
    media: _optionalQuizMedia(json['media']),
    isSelected: json['is_selected'] == true || json['is_selected'] == 1,
    isCorrect: json['is_correct'] == null
        ? null
        : json['is_correct'] == true || json['is_correct'] == 1,
  );
}

class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.text,
    required this.displayOrder,
    required this.options,
    this.materialId,
    this.media,
    this.selectedOptionId,
    this.isCorrect,
    this.explanation,
  });

  final int id;
  final int? materialId;
  final String text;
  final int displayOrder;
  final QuizMedia? media;
  final List<QuizOption> options;
  final int? selectedOptionId;
  final bool? isCorrect;
  final String? explanation;

  factory QuizQuestion.fromJson(Map<String, Object?> json) {
    final values = json['options'];
    if (values is! List) {
      throw const LearningApiException('Pilihan jawaban tidak valid.');
    }
    return QuizQuestion(
      id: _requiredInt(json['id'], 'ID pertanyaan'),
      materialId: _optionalInt(json['material_id']),
      text: _requiredString(json['question_text'], 'Pertanyaan'),
      displayOrder: _requiredInt(json['display_order'], 'Urutan pertanyaan'),
      media: _optionalQuizMedia(json['media']),
      options: values
          .map((value) => QuizOption.fromJson(_map(value)))
          .toList(growable: false),
      selectedOptionId: _optionalInt(json['selected_option_id']),
      isCorrect: json['is_correct'] == null
          ? null
          : json['is_correct'] == true || json['is_correct'] == 1,
      explanation: _optionalString(json['explanation']),
    );
  }
}

class QuizAttempt {
  const QuizAttempt({
    required this.id,
    required this.quizId,
    required this.title,
    required this.number,
    required this.status,
    required this.totalQuestions,
    required this.correctAnswers,
    required this.startedAt,
    this.score,
    this.completedAt,
  });

  final int id;
  final int quizId;
  final String title;
  final int number;
  final String status;
  final int totalQuestions;
  final int correctAnswers;
  final String startedAt;
  final double? score;
  final String? completedAt;

  factory QuizAttempt.fromJson(Map<String, Object?> json) => QuizAttempt(
    id: _requiredInt(json['attempt_id'], 'ID percobaan'),
    quizId: _requiredInt(json['quiz_id'], 'ID kuis'),
    title: _requiredString(json['quiz_title'], 'Judul kuis'),
    number: _requiredInt(json['attempt_number'], 'Nomor percobaan'),
    status: _requiredString(json['attempt_status'], 'Status percobaan'),
    totalQuestions: _requiredInt(json['total_questions'], 'Jumlah soal'),
    correctAnswers: _optionalInt(json['correct_answers']) ?? 0,
    startedAt: _optionalString(json['started_at']) ?? '',
    score: _optionalDouble(json['score']),
    completedAt: _optionalString(json['completed_at']),
  );
}

class QuizAttemptContent {
  const QuizAttemptContent({required this.attempt, required this.questions});

  final QuizAttempt attempt;
  final List<QuizQuestion> questions;

  factory QuizAttemptContent.fromJson(Map<String, Object?> json) {
    final values = json['questions'];
    if (values is! List) {
      throw const LearningApiException('Daftar soal kuis tidak valid.');
    }
    return QuizAttemptContent(
      attempt: QuizAttempt.fromJson(_map(json['attempt'])),
      questions: values
          .map((value) => QuizQuestion.fromJson(_map(value)))
          .toList(growable: false),
    );
  }
}

class LearningProgressSummary {
  const LearningProgressSummary({
    required this.totalMaterials,
    required this.completedMaterials,
    required this.recentMaterials,
    this.inProgressMaterials = 0,
    this.notStartedMaterials = 0,
    this.quizAttempts = 0,
    this.completedQuizAttempts = 0,
    this.averageQuizScore,
    this.practiceSessions = 0,
    this.completedPracticeSessions = 0,
    this.totalPracticeDurationSeconds = 0,
    this.recentQuizAttempts = const [],
    this.recentPracticeSessions = const [],
  });

  final int totalMaterials;
  final int completedMaterials;
  final List<LearningRecentMaterial> recentMaterials;
  final int inProgressMaterials;
  final int notStartedMaterials;
  final int quizAttempts;
  final int completedQuizAttempts;
  final double? averageQuizScore;
  final int practiceSessions;
  final int completedPracticeSessions;
  final int totalPracticeDurationSeconds;
  final List<QuizAttemptSummary> recentQuizAttempts;
  final List<PracticeSession> recentPracticeSessions;

  factory LearningProgressSummary.fromJson(Map<String, Object?> json) {
    final materials = _map(json['materials']);
    final recent = materials['recent'];
    if (recent is! List) {
      throw const LearningApiException('Riwayat materi tidak valid.');
    }
    final quizzes = _map(json['quizzes']);
    final quizRecent = quizzes['recent'];
    if (quizRecent is! List) {
      throw const LearningApiException('Riwayat kuis tidak valid.');
    }
    final practice = _map(json['practice']);
    final practiceRecent = practice['recent'];
    if (practiceRecent is! List) {
      throw const LearningApiException('Riwayat praktik tidak valid.');
    }
    return LearningProgressSummary(
      totalMaterials: _requiredInt(materials['total'], 'Jumlah materi'),
      completedMaterials: _requiredInt(
        materials['completed'],
        'Jumlah materi selesai',
      ),
      recentMaterials: recent
          .map((item) => LearningRecentMaterial.fromJson(_map(item)))
          .toList(growable: false),
      inProgressMaterials: _requiredInt(
        materials['in_progress'],
        'Materi sedang dipelajari',
      ),
      notStartedMaterials: _requiredInt(
        materials['not_started'],
        'Materi belum dimulai',
      ),
      quizAttempts: _requiredInt(quizzes['total_attempts'], 'Jumlah kuis'),
      completedQuizAttempts: _requiredInt(
        quizzes['completed_attempts'],
        'Kuis selesai',
      ),
      averageQuizScore: _optionalDouble(quizzes['average_score']),
      practiceSessions: _requiredInt(
        practice['total_sessions'],
        'Jumlah sesi latihan',
      ),
      completedPracticeSessions: _requiredInt(
        practice['completed_sessions'],
        'Sesi latihan selesai',
      ),
      totalPracticeDurationSeconds: _requiredInt(
        practice['total_duration_seconds'],
        'Durasi latihan',
      ),
      recentQuizAttempts: quizRecent
          .map((item) => QuizAttemptSummary.fromJson(_map(item)))
          .toList(growable: false),
      recentPracticeSessions: practiceRecent
          .map((item) => PracticeSession.fromJson(_map(item)))
          .toList(growable: false),
    );
  }
}

class PracticeSession {
  const PracticeSession({
    required this.id,
    required this.materialId,
    required this.title,
    required this.assessmentStatus,
    this.practiceType,
    this.startedAt,
    this.endedAt,
    this.durationSeconds,
  });

  final int id;
  final int materialId;
  final String title;
  final String assessmentStatus;
  final String? practiceType;
  final String? startedAt;
  final String? endedAt;
  final int? durationSeconds;

  factory PracticeSession.fromJson(Map<String, Object?> json) {
    return PracticeSession(
      id: _requiredInt(json['session_id'], 'ID sesi praktik'),
      materialId: _requiredInt(json['material_id'], 'ID materi praktik'),
      title: _requiredString(json['material_title'], 'Judul materi praktik'),
      assessmentStatus: _requiredString(
        json['assessment_status'],
        'Status penilaian praktik',
      ),
      practiceType: _optionalString(json['practice_type']),
      startedAt: _optionalString(json['started_at']),
      endedAt: _optionalString(json['ended_at']),
      durationSeconds: _optionalInt(json['duration_seconds']),
    );
  }
}

abstract interface class LearningApi {
  Map<String, String> get mediaHeaders;

  Uri mediaUri(LearningMedia media);

  Future<List<LearningCategory>> getCategories();

  Future<LearningProgressSummary> getLearningProgress();

  Future<List<LearningMaterialProgress>> getMaterialProgressList();

  Future<List<QuizAttemptSummary>> getQuizAttempts();

  Future<List<LearnerQuiz>> getQuizzes({int? categoryId});

  Future<QuizAttemptContent> startQuizAttempt(int quizId);

  Future<void> saveQuizAnswer({
    required int attemptId,
    required int questionId,
    required int selectedOptionId,
  });

  Future<void> submitQuizAttempt(int attemptId);

  Future<QuizAttemptContent> getQuizAttemptDetail(int attemptId);

  Future<void> abandonQuizAttempt(int attemptId);

  Future<List<PracticeSession>> getPracticeSessions();

  Future<List<LearningMaterial>> getMaterials(int categoryId);

  Future<LearningMaterialDetail> getMaterialDetail(int materialId);

  Future<String?> getMaterialProgress(int materialId);

  Future<void> markMaterialOpened(int materialId);

  Future<void> markMaterialCompleted(int materialId);

  Future<PracticeSession> startPracticeSession(int materialId);

  Future<void> endPracticeSession(int sessionId);
}

class LearningApiException implements Exception {
  const LearningApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

extension LearningMediaStreaming on LearningApi {
  Future<Uri> getAuthorizedMediaStreamUri(LearningMedia media) {
    if (this is LearningApiClient) {
      return (this as LearningApiClient).getMediaStreamUri(media);
    }
    return Future.error(const MediaStreamException(null));
  }
}

class LearningApiClient implements LearningApi {
  LearningApiClient({
    required this.accessToken,
    ApiTransport? transport,
    Uri? baseUri,
  }) : _transport = transport ?? browser.BrowserApiTransport(),
       _baseUri = baseUri ?? _defaultBaseUri;

  static final _defaultBaseUri = Uri.parse(
    const String.fromEnvironment(
      'ISYARATQU_API_BASE_URL',
      defaultValue: 'http://127.0.0.1:8000',
    ),
  );

  final String? Function() accessToken;
  final ApiTransport _transport;
  final Uri _baseUri;

  @override
  Map<String, String> get mediaHeaders {
    final token = accessToken();
    return token == null ? const {} : {'Authorization': 'Bearer $token'};
  }

  @override
  Uri mediaUri(LearningMedia media) => _baseUri.resolve(media.filePath);

  Future<Uri> getMediaStreamUri(LearningMedia media) async {
    try {
      final response = await _request(
        '/api/material-media/stream-ticket',
        method: 'POST',
        body: {'media_id': media.id},
      );
      final path = _map(response['data'])['file_path'];
      if (path is! String || !path.startsWith('/api/material-media/stream?')) {
        throw const MediaStreamException(null);
      }
      return _baseUri.resolve(path);
    } on LearningApiException catch (error) {
      throw MediaStreamException(error.statusCode);
    }
  }

  @override
  Future<List<LearningCategory>> getCategories() async {
    final response = await _request('/api/categories');
    final data = _map(response['data']);
    final items = data['categories'];
    if (items is! List) {
      throw const LearningApiException('Daftar kategori tidak valid.');
    }
    return items.map((item) => LearningCategory.fromJson(_map(item))).toList();
  }

  @override
  Future<LearningProgressSummary> getLearningProgress() async {
    final response = await _request('/api/learning/progress');
    return LearningProgressSummary.fromJson(_map(response['data']));
  }

  @override
  Future<List<LearningMaterialProgress>> getMaterialProgressList() async {
    final response = await _request('/api/learning/material-progress');
    final items = _map(response['data'])['materials'];
    if (items is! List) {
      throw const LearningApiException('Daftar progres materi tidak valid.');
    }
    return items
        .map((item) => LearningMaterialProgress.fromJson(_map(item)))
        .toList(growable: false);
  }

  @override
  Future<List<QuizAttemptSummary>> getQuizAttempts() async {
    final response = await _request('/api/quiz-attempts');
    final items = _map(response['data'])['attempts'];
    if (items is! List) {
      throw const LearningApiException('Riwayat kuis tidak valid.');
    }
    return items
        .map((item) => QuizAttemptSummary.fromJson(_map(item)))
        .toList(growable: false);
  }

  @override
  Future<List<LearnerQuiz>> getQuizzes({int? categoryId}) async {
    final uri = _baseUri.replace(
      path: '/api/quizzes',
      queryParameters: categoryId == null
          ? null
          : {'category_id': '$categoryId'},
    );
    final response = await _requestUri(uri);
    final items = _map(response['data'])['quizzes'];
    if (items is! List) {
      throw const LearningApiException('Daftar kuis tidak valid.');
    }
    return items
        .map((item) => LearnerQuiz.fromJson(_map(item)))
        .toList(growable: false);
  }

  @override
  Future<QuizAttemptContent> startQuizAttempt(int quizId) async {
    final response = await _request(
      '/api/quiz-attempts',
      method: 'POST',
      body: {'quiz_id': quizId},
    );
    return QuizAttemptContent.fromJson(_map(response['data']));
  }

  @override
  Future<void> saveQuizAnswer({
    required int attemptId,
    required int questionId,
    required int selectedOptionId,
  }) async {
    await _request(
      '/api/quiz-attempts/answer',
      method: 'POST',
      body: {
        'attempt_id': attemptId,
        'question_id': questionId,
        'selected_option_id': selectedOptionId,
      },
    );
  }

  @override
  Future<void> submitQuizAttempt(int attemptId) async {
    await _request(
      '/api/quiz-attempts/submit',
      method: 'POST',
      body: {'attempt_id': attemptId},
    );
  }

  @override
  Future<QuizAttemptContent> getQuizAttemptDetail(int attemptId) async {
    final uri = _baseUri.replace(
      path: '/api/quiz-attempts',
      queryParameters: {'id': '$attemptId'},
    );
    final response = await _requestUri(uri);
    return QuizAttemptContent.fromJson(_map(response['data']));
  }

  @override
  Future<void> abandonQuizAttempt(int attemptId) async {
    await _request(
      '/api/quiz-attempts/abandon',
      method: 'POST',
      body: {'attempt_id': attemptId},
    );
  }

  @override
  Future<List<PracticeSession>> getPracticeSessions() async {
    final response = await _request('/api/practice-sessions');
    final items = _map(response['data'])['sessions'];
    if (items is! List) {
      throw const LearningApiException('Riwayat latihan tidak valid.');
    }
    return items
        .map((item) => PracticeSession.fromJson(_map(item)))
        .toList(growable: false);
  }

  @override
  Future<List<LearningMaterial>> getMaterials(int categoryId) async {
    final uri = _baseUri.replace(
      path: '/api/materials',
      queryParameters: {'category_id': '$categoryId'},
    );
    final response = await _requestUri(uri);
    final items = _map(response['data'])['materials'];
    if (items is! List) {
      throw const LearningApiException('Daftar materi tidak valid.');
    }
    return items.map((item) => LearningMaterial.fromJson(_map(item))).toList();
  }

  @override
  Future<LearningMaterialDetail> getMaterialDetail(int materialId) async {
    final uri = _baseUri.replace(
      path: '/api/materials',
      queryParameters: {'id': '$materialId'},
    );
    final response = await _requestUri(uri);
    return LearningMaterialDetail.fromJson(_map(response['data']));
  }

  @override
  Future<String?> getMaterialProgress(int materialId) async {
    final uri = _baseUri.replace(
      path: '/api/learning/material-progress',
      queryParameters: {'material_id': '$materialId'},
    );
    final response = await _requestUri(uri);
    final materials = _map(response['data'])['materials'];
    if (materials is! List || materials.isEmpty) return null;
    return _requiredString(
      _map(materials.first)['progress_status'],
      'Status progres materi',
    );
  }

  @override
  Future<void> markMaterialOpened(int materialId) async {
    await _request(
      '/api/learning/material-progress/open',
      method: 'POST',
      body: {'material_id': materialId},
    );
  }

  @override
  Future<void> markMaterialCompleted(int materialId) async {
    await _request(
      '/api/learning/material-progress/complete',
      method: 'POST',
      body: {'material_id': materialId},
    );
  }

  @override
  Future<PracticeSession> startPracticeSession(int materialId) async {
    final response = await _request(
      '/api/practice-sessions',
      method: 'POST',
      body: {'material_id': materialId, 'practice_type': 'camera'},
    );
    return PracticeSession.fromJson(_map(_map(response['data'])['session']));
  }

  @override
  Future<void> endPracticeSession(int sessionId) async {
    await _request(
      '/api/practice-sessions/end',
      method: 'POST',
      body: {'session_id': sessionId},
    );
  }

  Future<Map<String, Object?>> _request(
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) {
    return _requestUri(_baseUri.resolve(path), method: method, body: body);
  }

  Future<Map<String, Object?>> _requestUri(
    Uri uri, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    final token = accessToken();
    if (token == null || token.isEmpty) {
      throw const LearningApiException(
        'Sesi belajar tidak ditemukan.',
        statusCode: 401,
      );
    }

    ApiTransportResponse transportResponse;
    try {
      transportResponse = await _transport
          .send(uri: uri, method: method, body: body, bearerToken: token)
          .timeout(const Duration(seconds: 25));
    } on Object {
      throw const LearningApiException(
        'Tidak dapat memuat materi. Periksa koneksi lalu coba lagi.',
      );
    }

    final response = _decode(transportResponse.body);
    if (transportResponse.statusCode < 200 ||
        transportResponse.statusCode >= 300 ||
        response['success'] != true) {
      final message = response['message'];
      throw LearningApiException(
        message is String && message.isNotEmpty
            ? message
            : 'Permintaan materi tidak dapat diproses.',
        statusCode: transportResponse.statusCode,
      );
    }
    return response;
  }

  Map<String, Object?> _decode(String body) {
    try {
      return _map(jsonDecode(body));
    } on FormatException {
      throw const LearningApiException('Respons server tidak dapat dibaca.');
    }
  }
}

QuizMedia? _optionalQuizMedia(Object? value) =>
    value == null ? null : QuizMedia.fromJson(_map(value));

Map<String, Object?> _map(Object? value) {
  if (value is Map<String, dynamic>) {
    return Map<String, Object?>.from(value);
  }
  throw const LearningApiException('Respons server tidak valid.');
}

int _requiredInt(Object? value, String label) {
  if (value is int) return value;
  if (value is String) {
    final parsed = int.tryParse(value);
    if (parsed != null) return parsed;
  }
  throw LearningApiException('$label tidak valid.');
}

int? _optionalInt(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is String) return int.tryParse(value);
  throw const LearningApiException('ID induk kategori tidak valid.');
}

double? _optionalDouble(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  throw const LearningApiException('Nilai angka tidak valid.');
}

String _requiredString(Object? value, String label) {
  if (value is String && value.isNotEmpty) return value;
  throw LearningApiException('$label tidak valid.');
}

String? _optionalString(Object? value) {
  if (value == null) return null;
  if (value is String) return value.isEmpty ? null : value;
  throw const LearningApiException('Data sumber materi tidak valid.');
}
