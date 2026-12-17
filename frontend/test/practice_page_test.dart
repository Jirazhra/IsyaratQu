import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/authenticated_video_preview.dart';
import 'package:isyaratqu_frontend/app/learning/learning_api.dart';
import 'package:isyaratqu_frontend/app/pages/practice_page.dart';
import 'package:isyaratqu_frontend/app/practice/practice_camera.dart';
import 'package:isyaratqu_frontend/core/theme/app_theme.dart';

void main() {
  testWidgets('asks the learner to choose a material when no ID is supplied', (
    tester,
  ) async {
    final api = _PracticeApi();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PracticePage(api: api, onBack: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pilih materi sebelum mulai latihan.'), findsOneWidget);
    expect(find.text('Kembali ke Belajar'), findsOneWidget);
    expect(find.text('Aktifkan Kamera'), findsNothing);
    expect(api.progressRequested, isFalse);
    expect(api.requestedMaterialIds, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'shows the collector only in debug and avoids practice sessions',
    (tester) async {
      final api = _PracticeApi(withMedia: false);
      final camera = _PracticeCamera();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PracticePage(
                api: api,
                onBack: () {},
                materialId: 11,
                cameraFactory: () => camera,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kolektor landmark pengembang'), findsOneWidget);
      expect(find.text('Kode peraga anonim'), findsOneWidget);
      expect(find.text('Ambil Sampel'), findsOneWidget);
      await tester.ensureVisible(find.text('Aktifkan Kamera Kolektor'));
      await tester.tap(find.text('Aktifkan Kamera Kolektor'));
      await tester.pumpAndSettle();
      expect(
        find.text('Pengambilan frame tidak didukung pada perangkat ini.'),
        findsOneWidget,
      );
      expect(api.startedMaterialId, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('collector category failure does not block the practice page', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PracticePage(
              api: _PracticeApi(categoryFailure: true),
              onBack: () {},
              materialId: 11,
              cameraFactory: _PracticeCamera.new,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('practice-material-badge')),
        matching: find.textContaining('Huruf Ba'),
      ),
      findsOneWidget,
    );
    expect(find.text('Kolektor kategori uji gagal.'), findsOneWidget);
    expect(find.text('Aktifkan Kamera'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'renders selected videos and images in API order and refreshes by material',
    (tester) async {
      final api = _PracticeApi(
        mediaByMaterial: {
          11: const [
            LearningMedia(
              id: 19,
              filePath: '/api/material-media/file?id=19',
              mediaType: 'video',
            ),
            LearningMedia(
              id: 21,
              filePath: '/api/material-media/file?id=21',
              mediaType: 'image',
            ),
            LearningMedia(
              id: 22,
              filePath: '/api/material-media/file?id=22',
              mediaType: 'video',
            ),
          ],
          12: const [
            LearningMedia(
              id: 20,
              filePath: '/api/material-media/file?id=20',
              mediaType: 'video',
            ),
          ],
        },
      );
      final camera = _PracticeCamera();
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PracticePage(
                api: api,
                onBack: () {},
                materialId: 11,
                cameraFactory: () => camera,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AuthenticatedVideoPreview), findsNWidgets(2));
      expect(
        tester
            .widgetList<AuthenticatedVideoPreview>(
              find.byType(AuthenticatedVideoPreview),
            )
            .every(
              (player) =>
                  player.headers == api.mediaHeaders &&
                  player.resolveStreamUri != null,
            ),
        isTrue,
      );
      final firstMaterialEntries = find
          .byWidgetPredicate(
            (widget) =>
                widget is AspectRatio &&
                widget.key is ValueKey &&
                (widget.key as ValueKey).value.toString().startsWith(
                  'practice-media-11-',
                ),
          )
          .evaluate()
          .map((element) => (element.widget.key as ValueKey).value)
          .toList();
      expect(firstMaterialEntries, [
        'practice-media-11-19',
        'practice-media-11-21',
        'practice-media-11-22',
      ]);
      expect(api.requestedMediaIds.toSet(), {19, 21, 22});

      await tester.ensureVisible(find.text('Aktifkan Kamera'));
      await tester.tap(find.text('Aktifkan Kamera'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PracticePage(
                api: api,
                onBack: () {},
                materialId: 12,
                cameraFactory: () => camera,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AuthenticatedVideoPreview), findsOneWidget);
      expect(
        find.byKey(const ValueKey('practice-media-12-20')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('practice-media-11-19')), findsNothing);
      expect(find.byKey(const ValueKey('practice-media-11-21')), findsNothing);
      expect(find.byKey(const ValueKey('practice-media-11-22')), findsNothing);
      expect(api.requestedMediaIds.toSet(), {19, 20, 21, 22});
      expect(api.requestedMaterialIds.toSet(), {11, 12});
      expect(find.text('Matikan Kamera'), findsNothing);
      await tester.ensureVisible(find.text('Aktifkan Kamera'));
      await tester.tap(find.text('Aktifkan Kamera'));
      await tester.pumpAndSettle();
      expect(api.startedMaterialId, 12);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shows only selected material media and refreshes on change', (
    tester,
  ) async {
    final api = _PracticeApi();
    final camera = _PracticeCamera();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PracticePage(
              api: api,
              onBack: () {},
              materialId: 11,
              cameraFactory: () => camera,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Huruf Ba ·'), findsOneWidget);
    expect(api.requestedMediaIds.last, 19);
    expect(api.requestedMaterialIds.toSet(), {11, 12});
    final mediaRequestsBeforeRetry = api.requestedMediaIds.length;
    await tester.tap(find.byKey(const ValueKey('practice-media-retry')));
    await tester.pumpAndSettle();
    expect(api.requestedMediaIds.length, greaterThan(mediaRequestsBeforeRetry));
    await tester.ensureVisible(find.text('Aktifkan Kamera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktifkan Kamera'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PracticePage(
              api: api,
              onBack: () {},
              materialId: 12,
              cameraFactory: () => camera,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Huruf Alif ·'), findsOneWidget);
    expect(api.requestedMediaIds.last, 20);
    expect(api.requestedMaterialIds.toSet(), {11, 12});
    expect(api.endedSessionId, 41);
    expect(camera.stopCount, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('does not show another sample when selected material has none', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PracticePage(
              api: _PracticeApi(withMedia: false),
              onBack: () {},
              materialId: 11,
              cameraFactory: _PracticeCamera.new,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Contoh isyarat untuk Huruf Ba belum tersedia.'),
      findsOneWidget,
    );
    expect(find.text('Aktifkan Kamera'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('camera permission denial is visible and retryable', (
    tester,
  ) async {
    final camera = _PracticeCamera(denied: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PracticePage(
              api: _PracticeApi(),
              onBack: () {},
              materialId: 11,
              cameraFactory: () => camera,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Aktifkan Kamera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktifkan Kamera'));
    await tester.pumpAndSettle();

    expect(find.text('Kamera belum diizinkan.'), findsOneWidget);
    expect(
      find.text('Izinkan kamera melalui pengaturan browser, lalu coba lagi.'),
      findsOneWidget,
    );
    expect(find.text('Coba Lagi'), findsOneWidget);
    expect(camera.stopCount, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('starts and ends an unassessed camera session', (tester) async {
    final api = _PracticeApi();
    final camera = _PracticeCamera();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PracticePage(
              api: api,
              onBack: () {},
              materialId: 11,
              cameraFactory: () => camera,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Aktifkan Kamera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktifkan Kamera'));
    await tester.pumpAndSettle();

    expect(api.startedMaterialId, 11);
    expect(find.text('Matikan Kamera'), findsOneWidget);
    await tester.tap(find.text('Selesai Latihan'));
    await tester.pumpAndSettle();

    expect(api.endedSessionId, 41);
    expect(find.text('Terima Kasih Sudah Berlatih!'), findsOneWidget);
    expect(find.textContaining('belum menilai'), findsOneWidget);
    expect(camera.stopCount, 1);
    await tester.tap(find.text('Latihan Lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Matikan Kamera'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps Alif unassessed when landmark detection is unavailable', (
    tester,
  ) async {
    final api = _PracticeApi();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PracticePage(
              api: api,
              onBack: () {},
              materialId: 12,
              cameraFactory: _PracticeCamera.new,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kamera belum diaktifkan'), findsOneWidget);
    expect(
      find.text('Penilaian prototipe: Belum dapat dinilai'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Aktifkan Kamera'));
    await tester.tap(find.text('Aktifkan Kamera'));
    await tester.pumpAndSettle();

    expect(find.text('Deteksi belum tersedia'), findsOneWidget);
    expect(
      find.text('Penilaian prototipe: Belum dapat dinilai'),
      findsOneWidget,
    );
    expect(find.textContaining('Gerakan cocok'), findsNothing);
    expect(find.textContaining('Coba perbaiki gerakan'), findsNothing);
    expect(api.startedMaterialId, 12);
    expect(tester.takeException(), isNull);
  });

  testWidgets('demo status is explicit and does not start or score a session', (
    tester,
  ) async {
    final api = _PracticeApi();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PracticePage(
              api: api,
              onBack: () {},
              materialId: 12,
              cameraFactory: _PracticeCamera.new,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('kitabah-demo-mode-toggle')),
    );
    await tester.tap(find.byKey(const ValueKey('kitabah-demo-mode-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('kitabah-demo-matchesTarget')));
    await tester.pumpAndSettle();
    expect(
      find.text('Gerakan cocok dengan contoh Alif · SIMULASI'),
      findsOneWidget,
    );
    expect(find.textContaining('SIMULASI'), findsOneWidget);
    expect(api.startedMaterialId, isNull);
    expect(api.endedSessionId, isNull);

    await tester.tap(
      find.byKey(const ValueKey('kitabah-demo-matchesOtherClass')),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Coba perbaiki gerakan untuk Alif · SIMULASI'),
      findsOneWidget,
    );
    expect(find.textContaining('SIMULASI'), findsOneWidget);
    expect(api.startedMaterialId, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stops the camera and ends the session when page is removed', (
    tester,
  ) async {
    final api = _PracticeApi();
    final camera = _PracticeCamera();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PracticePage(
              api: api,
              onBack: () {},
              materialId: 11,
              cameraFactory: () => camera,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Aktifkan Kamera'));
    await tester.tap(find.text('Aktifkan Kamera'));
    await tester.pumpAndSettle();

    expect(camera.stopCount, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(camera.stopCount, 1);
    expect(api.endedSessionId, 41);
  });

  testWidgets('practice panels reflow at phone and desktop widths', (
    tester,
  ) async {
    for (final size in [const Size(390, 844), const Size(1280, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PracticePage(
                api: _PracticeApi(),
                onBack: () {},
                materialId: 11,
                cameraFactory: _PracticeCamera.new,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1.  Lihat Contoh'), findsOneWidget);
      expect(find.text('2.  Coba Tirukan'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}

class _PracticeApi implements LearningApi {
  _PracticeApi({
    this.withMedia = true,
    this.mediaByMaterial,
    this.categoryFailure = false,
  });

  final bool withMedia;
  final bool categoryFailure;
  final Map<int, List<LearningMedia>>? mediaByMaterial;
  int? startedMaterialId;
  int? endedSessionId;
  bool progressRequested = false;
  final List<int> requestedMaterialIds = [];
  final List<int> requestedMediaIds = [];

  static const material = LearningMaterial(
    id: 11,
    categoryId: 7,
    title: 'Huruf Ba',
    arabicText: 'ب',
    instruction: 'Perhatikan posisi tangan.',
    displayOrder: 1,
  );

  static const alternateMaterial = LearningMaterial(
    id: 12,
    categoryId: 7,
    title: 'Huruf Alif',
    arabicText: 'ا',
    instruction: 'Amati contoh materi ini.',
    displayOrder: 0,
  );

  @override
  Map<String, String> get mediaHeaders => const {
    'Authorization': 'Bearer learner-fixture-token',
  };

  @override
  Uri mediaUri(LearningMedia media) {
    requestedMediaIds.add(media.id);
    return Uri.parse('http://localhost${media.filePath}');
  }

  @override
  Future<List<LearningCategory>> getCategories() async {
    if (categoryFailure) {
      throw const LearningApiException('Kolektor kategori uji gagal.');
    }
    return const [
      LearningCategory(
        id: 7,
        name: 'Kenali Huruf',
        slug: 'kenali-huruf',
        displayOrder: 1,
        publishedMaterialCount: 2,
      ),
    ];
  }

  @override
  Future<LearningProgressSummary> getLearningProgress() async =>
      _getLearningProgress();

  Future<LearningProgressSummary> _getLearningProgress() async {
    progressRequested = true;
    return const LearningProgressSummary(
      totalMaterials: 1,
      completedMaterials: 0,
      recentMaterials: [],
    );
  }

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
  Future<List<LearningMaterial>> getMaterials(int categoryId) async =>
      categoryId == 7 ? const [material, alternateMaterial] : const [];

  @override
  Future<LearningMaterialDetail> getMaterialDetail(int materialId) async {
    requestedMaterialIds.add(materialId);
    final selectedMaterial = materialId == 12 ? alternateMaterial : material;
    return LearningMaterialDetail(
      material: selectedMaterial,
      media:
          mediaByMaterial?[materialId] ??
          (withMedia
              ? [
                  LearningMedia(
                    id: materialId == 12 ? 20 : 19,
                    filePath:
                        '/api/material-media/file?id=${materialId == 12 ? 20 : 19}',
                    mediaType: 'image',
                    altText: 'Contoh isyarat untuk ${selectedMaterial.title}',
                    isPrimary: true,
                  ),
                ]
              : const []),
    );
  }

  @override
  Future<String?> getMaterialProgress(int materialId) async => null;

  @override
  Future<void> markMaterialOpened(int materialId) async {}

  @override
  Future<void> markMaterialCompleted(int materialId) async {}

  @override
  Future<PracticeSession> startPracticeSession(int materialId) async {
    startedMaterialId = materialId;
    return const PracticeSession(
      id: 41,
      materialId: 11,
      title: 'Huruf Ba',
      assessmentStatus: 'not_assessed',
    );
  }

  @override
  Future<void> endPracticeSession(int sessionId) async {
    endedSessionId = sessionId;
  }
}

class _PracticeCamera implements PracticeCamera {
  _PracticeCamera({this.denied = false});

  final bool denied;
  int stopCount = 0;

  @override
  Widget get preview => const ColoredBox(color: Colors.black);

  @override
  bool get supportsFrameCapture => false;

  @override
  Future<PracticeCameraFrame?> captureFrame() async => null;

  @override
  Future<void> start() async {
    if (denied) {
      throw const PracticeCameraException(PracticeCameraFailure.denied);
    }
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }
}
