import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/learning/learning_api.dart';
import 'package:isyaratqu_frontend/app/pages/learner_quiz_pages.dart';

void main() {
  testWidgets('quiz list uses published API data and starts selected quiz', (
    tester,
  ) async {
    final api = _QuizApi();
    int? startedQuizId;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LearnerQuizListPage(
            api: api,
            onStart: (quiz) => startedQuizId = quiz.id,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kuis Huruf Terbit'), findsOneWidget);
    expect(find.text('1 soal'), findsOneWidget);
    await tester.tap(find.text('Mulai Kuis'));
    expect(startedQuizId, 9);
  });

  testWidgets(
    'answer feedback is withheld until the completed attempt result',
    (tester) async {
      final api = _QuizApi();
      int? completedAttemptId;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LearnerQuizAttemptPage(
              api: api,
              quizId: 9,
              onCompleted: (id) => completedAttemptId = id,
              onExit: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Manakah pilihan sesuai?'), findsOneWidget);
      await tester.tap(find.text('Alif'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Jawaban benar'), findsNothing);

      await tester.tap(find.text('Selesaikan Kuis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kirim Jawaban'));
      await tester.pumpAndSettle();

      expect(api.savedAnswers, [
        (attemptId: 41, questionId: 81, optionId: 811),
      ]);
      expect(api.submittedAttemptIds, [41]);
      expect(completedAttemptId, 41);
    },
  );

  testWidgets('result page shows server score and answer explanation', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LearnerQuizResultPage(
            api: _QuizApi(completed: true),
            attemptId: 41,
            onRetry: (_) {},
            onProgress: () {},
            onLearn: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kuis Selesai!'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.textContaining('Jawaban benar: Alif'), findsOneWidget);
    expect(find.text('Pembahasan dari server.'), findsOneWidget);
  });
}

class _QuizApi implements LearningApi {
  _QuizApi({this.completed = false});

  final bool completed;
  final savedAnswers = <({int attemptId, int questionId, int optionId})>[];
  final submittedAttemptIds = <int>[];

  @override
  Map<String, String> get mediaHeaders => const {};

  @override
  Uri mediaUri(LearningMedia media) =>
      Uri.parse('http://localhost${media.filePath}');

  @override
  Future<List<LearningCategory>> getCategories() async => const [];

  @override
  Future<LearningProgressSummary> getLearningProgress() async =>
      const LearningProgressSummary(
        totalMaterials: 0,
        completedMaterials: 0,
        recentMaterials: [],
      );

  @override
  Future<List<LearningMaterialProgress>> getMaterialProgressList() async =>
      const [];

  @override
  Future<List<QuizAttemptSummary>> getQuizAttempts() async => const [];

  @override
  Future<List<LearnerQuiz>> getQuizzes({int? categoryId}) async => const [
    LearnerQuiz(
      id: 9,
      categoryId: 7,
      categoryName: 'Huruf Hijaiyah',
      title: 'Kuis Huruf Terbit',
      description: 'Kuis dari data fixture pengujian.',
      questionCount: 1,
    ),
  ];

  @override
  Future<QuizAttemptContent> startQuizAttempt(int quizId) async =>
      _content(isCompleted: false);

  @override
  Future<void> saveQuizAnswer({
    required int attemptId,
    required int questionId,
    required int selectedOptionId,
  }) async {
    savedAnswers.add((
      attemptId: attemptId,
      questionId: questionId,
      optionId: selectedOptionId,
    ));
  }

  @override
  Future<void> submitQuizAttempt(int attemptId) async {
    submittedAttemptIds.add(attemptId);
  }

  @override
  Future<QuizAttemptContent> getQuizAttemptDetail(int attemptId) async =>
      _content(isCompleted: completed);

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

  QuizAttemptContent _content({required bool isCompleted}) {
    return QuizAttemptContent(
      attempt: QuizAttempt(
        id: 41,
        quizId: 9,
        title: 'Kuis Huruf Terbit',
        number: 1,
        status: isCompleted ? 'completed' : 'in_progress',
        totalQuestions: 1,
        correctAnswers: isCompleted ? 1 : 0,
        startedAt: '2026-12-16 10:00:00',
        score: isCompleted ? 100 : null,
      ),
      questions: [
        QuizQuestion(
          id: 81,
          text: 'Manakah pilihan sesuai?',
          displayOrder: 1,
          options: [
            QuizOption(
              id: 811,
              displayOrder: 1,
              text: 'Alif',
              isSelected: isCompleted,
              isCorrect: isCompleted ? true : null,
            ),
            QuizOption(id: 812, displayOrder: 2, text: 'Ba'),
          ],
          selectedOptionId: isCompleted ? 811 : null,
          isCorrect: isCompleted ? true : null,
          explanation: isCompleted ? 'Pembahasan dari server.' : null,
        ),
      ],
    );
  }
}
