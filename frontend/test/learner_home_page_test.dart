import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/learning/learning_api.dart';
import 'package:isyaratqu_frontend/app/pages/learner_home_page.dart';
import 'package:isyaratqu_frontend/core/theme/app_theme.dart';

void main() {
  testWidgets(
    'greets the API user and resumes the most recent published item',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = _HomeLearningApi(_progressWithRecentMaterial);
      LearningRecentMaterial? resumed;
      var learnOpened = false;
      var practiceOpened = false;
      var quizzesOpened = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: LearnerHomePage(
                  api: api,
                  displayName: 'Fatimah',
                  onLearn: () => learnOpened = true,
                  onResumeMaterial: (material) => resumed = material,
                  onPractice: () => practiceOpened = true,
                  onQuizzes: () => quizzesOpened = true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Assalamu’alaikum, Fatimah!'), findsOneWidget);
      expect(find.text('Materi terakhir: Huruf Ba'), findsOneWidget);
      expect(find.text('2 dari 8 materi selesai'), findsOneWidget);
      expect(find.text('Pilih Materi'), findsOneWidget);
      expect(find.text('Pilih Kuis'), findsOneWidget);

      final resumeButton = find.widgetWithText(
        ElevatedButton,
        'Lanjutkan Belajar',
      );
      await tester.ensureVisible(resumeButton);
      await tester.pumpAndSettle();
      await tester.tap(resumeButton);
      expect(resumed?.materialId, 27);
      expect(learnOpened, isFalse);

      await tester.tap(find.text('Pilih Materi'));
      expect(practiceOpened, isTrue);
      await tester.tap(find.text('Pilih Kuis'));
      expect(quizzesOpened, isTrue);

      final helpButton = find.text('Bantuan');
      await tester.ensureVisible(helpButton);
      await tester.pumpAndSettle();
      await tester.tap(helpButton);
      await tester.pumpAndSettle();
      expect(find.text('Petunjuk Belajar'), findsOneWidget);
      expect(find.byType(ModalBarrier), findsWidgets);
      expect(learnOpened, isFalse);
      await tester.tap(find.byTooltip('Tutup bantuan'));
      await tester.pumpAndSettle();
      expect(find.text('Petunjuk Belajar'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'shows honest empty state and keeps stage entry actions connected',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var learnOpened = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: LearnerHomePage(
                  api: _HomeLearningApi(_emptyProgress),
                  displayName: 'Sahabat',
                  onLearn: () => learnOpened = true,
                  onResumeMaterial: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Belum mulai? Yuk, kenali huruf pertama.'),
        findsOneWidget,
      );
      expect(find.text('Materi belum tersedia.'), findsOneWidget);
      expect(find.text('Materi terakhir: Huruf Ba'), findsNothing);
      expect(find.text('Pilih Materi'), findsOneWidget);
      expect(find.text('Pilih Kuis'), findsOneWidget);

      for (final stage in ['Kenali Harakat', 'Gabungkan', 'Baca Bertahap']) {
        expect(find.text(stage), findsOneWidget);
      }
      expect(find.text('Lihat Tahap'), findsNWidgets(3));

      final startButtons = find.widgetWithText(ElevatedButton, 'Mulai Belajar');
      await tester.ensureVisible(startButtons.first);
      await tester.pumpAndSettle();
      await tester.tap(startButtons.first);
      expect(learnOpened, isTrue);

      final stageButtons = find.widgetWithText(ElevatedButton, 'Lihat Tahap');
      await tester.ensureVisible(stageButtons.first);
      await tester.tap(stageButtons.first);
      expect(learnOpened, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('keeps home content within phone, tablet, and desktop widths', (
    tester,
  ) async {
    for (final width in [375.0, 768.0, 1440.0]) {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: LearnerHomePage(
                  api: _HomeLearningApi(_emptyProgress),
                  displayName: 'Sahabat',
                  onLearn: () {},
                  onResumeMaterial: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'viewport width $width');
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}

final _progressWithRecentMaterial = LearningProgressSummary(
  totalMaterials: 8,
  completedMaterials: 2,
  recentMaterials: const [
    LearningRecentMaterial(
      materialId: 27,
      title: 'Huruf Ba',
      progressStatus: 'in_progress',
      publicationStatus: 'published',
    ),
  ],
);

const _emptyProgress = LearningProgressSummary(
  totalMaterials: 0,
  completedMaterials: 0,
  recentMaterials: [],
);

class _HomeLearningApi implements LearningApi {
  const _HomeLearningApi(this.summary);

  final LearningProgressSummary summary;

  @override
  Map<String, String> get mediaHeaders => const {};

  @override
  Uri mediaUri(LearningMedia media) => Uri.parse(media.filePath);

  @override
  Future<List<LearningCategory>> getCategories() async => const [];

  @override
  Future<LearningProgressSummary> getLearningProgress() async => summary;

  @override
  Future<List<LearningMaterialProgress>> getMaterialProgressList() async =>
      const [];

  @override
  Future<List<QuizAttemptSummary>> getQuizAttempts() async => const [];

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
  Future<List<PracticeSession>> getPracticeSessions() async => const [];

  @override
  Future<List<LearningMaterial>> getMaterials(int categoryId) async => const [];

  @override
  Future<LearningMaterialDetail> getMaterialDetail(int materialId) =>
      throw UnimplementedError();

  @override
  Future<String?> getMaterialProgress(int materialId) async => null;

  @override
  Future<void> markMaterialOpened(int materialId) async {}

  @override
  Future<void> markMaterialCompleted(int materialId) async {}

  @override
  Future<PracticeSession> startPracticeSession(int materialId) =>
      throw UnimplementedError();

  @override
  Future<void> endPracticeSession(int sessionId) async {}
}
