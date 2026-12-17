import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/learning/learning_api.dart';
import 'package:isyaratqu_frontend/app/pages/progress_page.dart';

void main() {
  testWidgets('renders backend summary and per-material statuses', (
    tester,
  ) async {
    final api = _ProgressApi();
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();

    expect(find.text('3'), findsOneWidget);
    expect(find.textContaining('dari 4 materi'), findsOneWidget);
    expect(find.text('Penyelesaian materi'), findsOneWidget);
    expect(find.text('75%'), findsOneWidget);
    expect(find.textContaining('1 materi sedang dipelajari'), findsOneWidget);
    expect(find.text('Huruf Ba'), findsOneWidget);
    expect(find.text('Selesai dipelajari'), findsOneWidget);
    expect(find.text('Huruf Ta'), findsOneWidget);
    expect(find.text('Sedang dipelajari'), findsOneWidget);
    expect(find.text('Huruf Alif'), findsOneWidget);
    expect(find.text('Belum dimulai'), findsOneWidget);
  });

  testWidgets('preserves quiz attempts and does not score practice sessions', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_ProgressApi()));
    await tester.pumpAndSettle();

    expect(find.text('Kuis Huruf · Percobaan 2'), findsOneWidget);
    expect(find.text('Kuis Huruf · Percobaan 1'), findsOneWidget);
    expect(find.text('4 dari 5 benar'), findsOneWidget);
    expect(find.text('3 dari 5 benar'), findsOneWidget);
    expect(find.text('Latihan kamera · Huruf Ba'), findsOneWidget);
    expect(find.text('Belum dinilai · 3 mnt'), findsOneWidget);
    expect(find.textContaining('akurasi'), findsNothing);
  });

  testWidgets('handles an empty history and offers retry after API failure', (
    tester,
  ) async {
    final api = _ProgressApi(empty: true);
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();
    expect(find.text('0%'), findsOneWidget);
    expect(find.text('Belum ada riwayat kuis.'), findsOneWidget);
    expect(find.text('Belum ada aktivitas latihan.'), findsOneWidget);

    api.fail = true;
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();
    expect(find.text('Progres belum dapat dimuat.'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
  });

  testWidgets('reflows without layout exceptions on phone and desktop widths', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final size in [const Size(390, 844), const Size(1366, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(_app(_ProgressApi()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}

Widget _app(LearningApi api) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: ProgressPage(key: UniqueKey(), api: api, onLearn: () {}),
    ),
  ),
);

class _ProgressApi implements LearningApi {
  _ProgressApi({this.empty = false});

  final bool empty;
  bool fail = false;

  static const _materials = [
    LearningMaterialProgress(
      materialId: 1,
      title: 'Huruf Ba',
      progressStatus: 'completed',
      publicationStatus: 'published',
      completedAt: '2026-12-16 10:00:00',
    ),
    LearningMaterialProgress(
      materialId: 2,
      title: 'Huruf Ta',
      progressStatus: 'in_progress',
      publicationStatus: 'published',
    ),
    LearningMaterialProgress(
      materialId: 3,
      title: 'Huruf Alif',
      progressStatus: 'not_started',
      publicationStatus: 'published',
    ),
  ];

  @override
  Map<String, String> get mediaHeaders => const {};

  @override
  Uri mediaUri(LearningMedia media) => Uri.parse(media.filePath);

  @override
  Future<List<LearningCategory>> getCategories() async => const [
    LearningCategory(
      id: 7,
      name: 'Kenali Huruf',
      slug: 'huruf-hijaiyah',
      displayOrder: 1,
      publishedMaterialCount: 3,
    ),
  ];

  @override
  Future<LearningProgressSummary> getLearningProgress() async {
    _ensureAvailable();
    return LearningProgressSummary(
      totalMaterials: empty ? 0 : 4,
      completedMaterials: empty ? 0 : 3,
      inProgressMaterials: empty ? 0 : 1,
      recentMaterials: const [],
      quizAttempts: empty ? 0 : 2,
      completedQuizAttempts: empty ? 0 : 2,
      practiceSessions: empty ? 0 : 1,
      completedPracticeSessions: empty ? 0 : 1,
    );
  }

  @override
  Future<List<LearningMaterialProgress>> getMaterialProgressList() async {
    _ensureAvailable();
    return empty ? const [] : _materials;
  }

  @override
  Future<List<QuizAttemptSummary>> getQuizAttempts() async {
    _ensureAvailable();
    if (empty) return const [];
    return const [
      QuizAttemptSummary(
        attemptId: 2,
        quizTitle: 'Kuis Huruf',
        attemptNumber: 2,
        status: 'completed',
        totalQuestions: 5,
        correctAnswers: 4,
        startedAt: '2026-12-16 10:00:00',
        completedAt: '2026-12-16 10:05:00',
        score: 80,
      ),
      QuizAttemptSummary(
        attemptId: 1,
        quizTitle: 'Kuis Huruf',
        attemptNumber: 1,
        status: 'completed',
        totalQuestions: 5,
        correctAnswers: 3,
        startedAt: '2026-12-15 10:00:00',
        completedAt: '2026-12-15 10:05:00',
        score: 60,
      ),
    ];
  }

  @override
  Future<List<LearnerQuiz>> getQuizzes({int? categoryId}) async => const [];

  @override
  Future<QuizAttemptContent> startQuizAttempt(int quizId) =>
      throw UnimplementedError();

  @override
  Future<void> saveQuizAnswer({
    required int attemptId,
    required int questionId,
    required int selectedOptionId,
  }) async {}

  @override
  Future<void> submitQuizAttempt(int attemptId) async {}

  @override
  Future<QuizAttemptContent> getQuizAttemptDetail(int attemptId) =>
      throw UnimplementedError();

  @override
  Future<void> abandonQuizAttempt(int attemptId) async {}

  @override
  Future<List<PracticeSession>> getPracticeSessions() async {
    _ensureAvailable();
    return empty
        ? const []
        : const [
            PracticeSession(
              id: 4,
              materialId: 1,
              title: 'Huruf Ba',
              assessmentStatus: 'not_assessed',
              practiceType: 'camera',
              startedAt: '2026-12-16 10:00:00',
              endedAt: '2026-12-16 10:03:00',
              durationSeconds: 180,
            ),
          ];
  }

  @override
  Future<LearningMaterialDetail> getMaterialDetail(int materialId) async {
    _ensureAvailable();
    final progress = _materials.firstWhere(
      (item) => item.materialId == materialId,
    );
    return LearningMaterialDetail(
      material: LearningMaterial(
        id: materialId,
        categoryId: 7,
        title: progress.title,
        displayOrder: materialId,
      ),
      media: const [],
    );
  }

  @override
  Future<String?> getMaterialProgress(int materialId) async => null;

  @override
  Future<List<LearningMaterial>> getMaterials(int categoryId) async => const [];

  @override
  Future<void> markMaterialCompleted(int materialId) async {}

  @override
  Future<void> markMaterialOpened(int materialId) async {}

  @override
  Future<PracticeSession> startPracticeSession(int materialId) =>
      throw UnimplementedError();

  @override
  Future<void> endPracticeSession(int sessionId) async {}

  void _ensureAvailable() {
    if (fail) throw const LearningApiException('API tidak tersedia.');
  }
}
