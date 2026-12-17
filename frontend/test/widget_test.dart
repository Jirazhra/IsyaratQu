import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:isyaratqu_frontend/app/auth/auth_api.dart';
import 'package:isyaratqu_frontend/app/learning/learning_api.dart';
import 'package:isyaratqu_frontend/main.dart';

class _FakeAuthApi implements AuthApi {
  _FakeAuthApi(this.user);

  final AuthUser user;
  int logoutCount = 0;

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async => AuthSession(
    user: user,
    accessToken: List.filled(64, 'b').join(),
    expiresAt: DateTime.utc(2026, 12, 15),
  );

  @override
  Future<RegistrationReceipt> register({
    required String displayName,
    required String username,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<AuthUser> currentUser() async => user;

  @override
  Future<void> logout() async {
    logoutCount++;
  }
}

void main() {
  testWidgets('renders the approved welcome entry page', (tester) async {
    final user = AuthUser(
      id: 1,
      username: 'naya',
      displayName: 'Naya',
      roles: const ['learner'],
    );
    await tester.pumpWidget(IsyaratQuApp(authApi: _FakeAuthApi(user)));
    await tester.pumpAndSettle();

    expect(find.byType(IsyaratQuApp), findsOneWidget);
    expect(find.text('Mulai Belajar'), findsOneWidget);
  });

  testWidgets('welcome start opens registration', (tester) async {
    final user = AuthUser(
      id: 1,
      username: 'naya',
      displayName: 'Naya',
      roles: const ['learner'],
    );
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(IsyaratQuApp(authApi: _FakeAuthApi(user)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mulai Belajar'));
    await tester.pumpAndSettle();

    expect(find.text('Buat Akun Kamu Yuk!'), findsOneWidget);
  });

  testWidgets('successful learner login opens its protected shell', (
    tester,
  ) async {
    final user = AuthUser(
      id: 1,
      username: 'naya',
      displayName: 'Naya',
      roles: const ['learner'],
    );
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      IsyaratQuApp(
        authApi: _FakeAuthApi(user),
        learningApi: _EmptyLearningApi(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Nama Pengguna'), 'naya');
    await tester.enterText(find.bySemanticsLabel('Kata Sandi'), 'secret123');
    await tester.tap(find.text('Masuk').first);
    await tester.pumpAndSettle();

    expect(find.text('Beranda'), findsNWidgets(2));
    expect(find.text('Naya'), findsOneWidget);
    expect(find.text('Perjalanan Belajar'), findsOneWidget);
    expect(find.textContaining('Naya!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('learner identity opens the read-only profile and returns home', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final user = AuthUser(
      id: 1,
      username: 'naya',
      displayName: 'Naya',
      roles: const ['learner'],
    );
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final authApi = _FakeAuthApi(user);
    await tester.pumpWidget(
      IsyaratQuApp(authApi: authApi, learningApi: _EmptyLearningApi()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Nama Pengguna'), 'naya');
    await tester.enterText(find.bySemanticsLabel('Kata Sandi'), 'secret123');
    await tester.tap(find.text('Masuk').first);
    await tester.pumpAndSettle();

    final accountButton = find.bySemanticsLabel('Akun Naya');
    var accountBounds = tester.getRect(accountButton);
    await tester.tapAt(
      Offset(accountBounds.left + 28, accountBounds.center.dy),
    );
    await tester.pumpAndSettle();

    expect(find.text('Profilku'), findsOneWidget);
    expect(find.text('Informasi Akun'), findsOneWidget);
    expect(find.text('Naya'), findsWidgets);
    expect(find.text('naya'), findsOneWidget);
    expect(find.text('Pelajar'), findsOneWidget);
    expect(find.text('Ganti Foto'), findsNothing);
    expect(find.text('Simpan Perubahan'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Kembali ke Beranda').first);
    await tester.pumpAndSettle();
    expect(find.text('Perjalanan Belajar'), findsOneWidget);

    accountBounds = tester.getRect(accountButton);
    await tester.tapAt(
      Offset(accountBounds.right - 28, accountBounds.center.dy),
    );
    await tester.pumpAndSettle();
    expect(find.text('Profilku'), findsOneWidget);

    await tester.tap(find.text('Kembali ke Beranda').first);
    await tester.pumpAndSettle();
    expect(find.text('Perjalanan Belajar'), findsOneWidget);

    accountBounds = tester.getRect(accountButton);
    await tester.tapAt(
      Offset(accountBounds.right - 28, accountBounds.center.dy),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Keluar dari Akun'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar dari Akun'));
    await tester.pumpAndSettle();
    expect(authApi.logoutCount, 1);
    expect(find.text('Masuk'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('sidebar practice selects a published material before practice', (
    tester,
  ) async {
    final user = AuthUser(
      id: 1,
      username: 'naya',
      displayName: 'Naya',
      roles: const ['learner'],
    );
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final learningApi = _EmptyLearningApi(withPracticeMaterials: true);
    await tester.pumpWidget(
      IsyaratQuApp(authApi: _FakeAuthApi(user), learningApi: learningApi),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Nama Pengguna'), 'naya');
    await tester.enterText(find.bySemanticsLabel('Kata Sandi'), 'secret123');
    await tester.tap(find.text('Masuk').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Latihan').first);
    await tester.pumpAndSettle();

    expect(find.text('Pilih materi latihan'), findsOneWidget);
    expect(find.text('Huruf Ba'), findsOneWidget);
    expect(learningApi.requestedCategoryIds, [7]);

    await tester.tap(find.text('Mulai Latihan'));
    await tester.pumpAndSettle();

    expect(find.text('Yuk, Latihan Isyarat!'), findsOneWidget);
    expect(find.textContaining('Huruf Ba ·'), findsOneWidget);
    expect(learningApi.requestedMaterialIds, [11]);
    expect(learningApi.requestedMediaIds.last, 19);

    await tester.tap(find.text('Belajar').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Lihat Huruf'));
    await tester.tap(find.text('Lihat Huruf'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Latihan dengan Kamera'));
    await tester.tap(find.text('Latihan dengan Kamera'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Huruf Ba ·'), findsOneWidget);
    expect(learningApi.requestedMaterialIds, [11, 11, 11]);
    expect(learningApi.requestedMediaIds.last, 19);
    expect(tester.takeException(), isNull);
  });

  testWidgets('practice selector recovers after a material API error', (
    tester,
  ) async {
    final user = AuthUser(
      id: 1,
      username: 'naya',
      displayName: 'Naya',
      roles: const ['learner'],
    );
    final learningApi = _EmptyLearningApi(
      withPracticeMaterials: true,
      failMaterials: true,
    );
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      IsyaratQuApp(authApi: _FakeAuthApi(user), learningApi: learningApi),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Nama Pengguna'), 'naya');
    await tester.enterText(find.bySemanticsLabel('Kata Sandi'), 'secret123');
    await tester.tap(find.text('Masuk').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Latihan').first);
    await tester.pumpAndSettle();

    expect(find.text('Materi latihan belum dapat dimuat.'), findsOneWidget);
    learningApi.failMaterials = false;
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();

    expect(find.text('Pilih materi latihan'), findsOneWidget);
    expect(find.text('Huruf Ba'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('practice selector shows an informative empty state', (
    tester,
  ) async {
    final user = AuthUser(
      id: 1,
      username: 'naya',
      displayName: 'Naya',
      roles: const ['learner'],
    );
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      IsyaratQuApp(
        authApi: _FakeAuthApi(user),
        learningApi: _EmptyLearningApi(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Nama Pengguna'), 'naya');
    await tester.enterText(find.bySemanticsLabel('Kata Sandi'), 'secret123');
    await tester.tap(find.text('Masuk').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Latihan').first);
    await tester.pumpAndSettle();

    expect(
      find.text('Belum ada materi latihan yang tersedia.'),
      findsOneWidget,
    );
    expect(find.text('Kembali ke Belajar'), findsOneWidget);
    expect(find.text('Mulai Latihan'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens letter detail with empty state when API has no category', (
    tester,
  ) async {
    final user = AuthUser(
      id: 1,
      username: 'naya',
      displayName: 'Naya',
      roles: const ['learner'],
    );
    final learningApi = _EmptyLearningApi();
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      IsyaratQuApp(authApi: _FakeAuthApi(user), learningApi: learningApi),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Nama Pengguna'), 'naya');
    await tester.enterText(find.bySemanticsLabel('Kata Sandi'), 'secret123');
    await tester.tap(find.text('Masuk').first);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Belajar').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Lihat Huruf'));
    await tester.tap(find.text('Lihat Huruf'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.text('Kembali ke Belajar'), findsOneWidget);
    expect(find.text('Kategori Kenali Huruf belum tersedia.'), findsOneWidget);
    expect(learningApi.requestedCategoryIds, isEmpty);
  });

  testWidgets('successful admin login opens the admin shell', (tester) async {
    final user = AuthUser(
      id: 2,
      username: 'admin',
      displayName: 'Admin IsyaratQu',
      roles: const ['admin'],
    );
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(IsyaratQuApp(authApi: _FakeAuthApi(user)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Nama Pengguna'), 'admin');
    await tester.enterText(find.bySemanticsLabel('Kata Sandi'), 'secret123');
    await tester.tap(find.text('Masuk').first);
    await tester.pumpAndSettle();

    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Admin IsyaratQu'), findsOneWidget);
  });
}

class _EmptyLearningApi implements LearningApi {
  _EmptyLearningApi({
    this.withPracticeMaterials = false,
    this.failMaterials = false,
  });

  final bool withPracticeMaterials;
  bool failMaterials;
  final List<int> requestedCategoryIds = [];
  final List<int> requestedMaterialIds = [];
  final List<int> requestedMediaIds = [];
  final List<int> openedMaterialIds = [];

  @override
  Map<String, String> get mediaHeaders => const {};

  @override
  Uri mediaUri(LearningMedia media) {
    requestedMediaIds.add(media.id);
    return Uri.parse('http://localhost${media.filePath}');
  }

  @override
  Future<List<LearningCategory>> getCategories() async => withPracticeMaterials
      ? const [
          LearningCategory(
            id: 7,
            name: 'Huruf Hijaiyah',
            slug: 'huruf-hijaiyah',
            displayOrder: 1,
            publishedMaterialCount: 1,
          ),
        ]
      : const [];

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
  Future<List<LearningMaterial>> getMaterials(int categoryId) async {
    requestedCategoryIds.add(categoryId);
    if (failMaterials) {
      throw const LearningApiException('Materi gagal dimuat.');
    }
    return withPracticeMaterials && categoryId == 7
        ? const [_practiceMaterial]
        : const [];
  }

  @override
  Future<LearningMaterialDetail> getMaterialDetail(int materialId) async {
    requestedMaterialIds.add(materialId);
    return const LearningMaterialDetail(
      material: _practiceMaterial,
      media: [
        LearningMedia(
          id: 19,
          filePath: '/api/material-media/file?id=19',
          mediaType: 'image',
          altText: 'Contoh isyarat Huruf Ba',
          isPrimary: true,
        ),
      ],
    );
  }

  @override
  Future<String?> getMaterialProgress(int materialId) async => 'not_started';

  @override
  Future<void> markMaterialOpened(int materialId) async {
    openedMaterialIds.add(materialId);
  }

  @override
  Future<void> markMaterialCompleted(int materialId) async {}

  @override
  Future<PracticeSession> startPracticeSession(int materialId) async =>
      const PracticeSession(
        id: 41,
        materialId: 11,
        title: 'Huruf Ba',
        assessmentStatus: 'not_assessed',
      );

  @override
  Future<void> endPracticeSession(int sessionId) async {}
}

const _practiceMaterial = LearningMaterial(
  id: 11,
  categoryId: 7,
  title: 'Huruf Ba',
  arabicText: 'ب',
  description: 'Contoh materi untuk alur tes.',
  instruction: 'Amati contoh materi.',
  displayOrder: 1,
);
