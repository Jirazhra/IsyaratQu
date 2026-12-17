import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/authenticated_video_preview.dart';
import 'package:isyaratqu_frontend/app/learning/learning_api.dart';
import 'package:isyaratqu_frontend/app/pages/learning_page.dart';
import 'package:isyaratqu_frontend/app/pages/letter_learning_page.dart';
import 'package:isyaratqu_frontend/core/theme/app_theme.dart';

void main() {
  group('LearningPage', () {
    testWidgets('shows the approved stages and opens Kenali Huruf', (
      tester,
    ) async {
      final api = _FakeLearningApi();
      LearningCategory? openedCategory;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const LearningPageHeader(),
                    LearningPage(
                      api: api,
                      onOpenLetters: (category) => openedCategory = category,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Belajar'), findsOneWidget);
      expect(find.text('Kenali Huruf'), findsOneWidget);
      expect(find.text('Kenali Harakat'), findsOneWidget);
      expect(find.text('Gabungkan'), findsOneWidget);
      expect(find.text('Baca Bertahap'), findsOneWidget);

      final lettersButton = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Lihat Huruf'),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(lettersButton.onPressed, isNotNull);

      final harakatButton = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Lihat Harakat'),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(harakatButton.onPressed, isNotNull);
      for (final label in ['Mulai Belajar', 'Lihat Materi']) {
        final button = tester.widget<ElevatedButton>(
          find.ancestor(
            of: find.text(label),
            matching: find.byType(ElevatedButton),
          ),
        );
        expect(button.onPressed, isNull);
      }

      await tester.ensureVisible(find.text('Lihat Huruf'));
      await tester.tap(find.text('Lihat Huruf'));
      expect(openedCategory?.slug, 'huruf-hijaiyah');

      await tester.ensureVisible(find.text('Lihat Harakat'));
      await tester.tap(find.text('Lihat Harakat'));
      expect(openedCategory?.slug, 'harakat');
    });

    testWidgets('help panel overlays the journey banner and closes', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: LearningPage(
                api: _FakeLearningApi(),
                onOpenLetters: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bantuan'));
      await tester.pumpAndSettle();
      expect(find.text('Bingung mulai dari mana?'), findsOneWidget);

      await tester.tap(find.text('Oke, Mengerti'));
      await tester.pumpAndSettle();
      expect(find.text('Bingung mulai dari mana?'), findsNothing);
    });

    testWidgets('opens Kenali Huruf without a category ID when unavailable', (
      tester,
    ) async {
      final api = _FakeLearningApi(categories: const []);
      LearningCategory? openedCategory;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: LearningPage(
                api: api,
                onOpenLetters: (category) => openedCategory = category,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Kategori Kenali Huruf belum tersedia. Detail tetap bisa dibuka.',
        ),
        findsOneWidget,
      );
      final button = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Lihat Huruf'),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(button.onPressed, isNotNull);
      await tester.ensureVisible(find.text('Lihat Huruf'));
      await tester.tap(find.text('Lihat Huruf'));
      expect(openedCategory, isNull);
    });

    testWidgets('maps an unfamiliar category by its API display order', (
      tester,
    ) async {
      final api = _FakeLearningApi(
        categories: const [
          LearningCategory(
            id: 8,
            name: 'Pengenalan Dasar',
            slug: 'dasar-awal',
            displayOrder: 1,
            publishedMaterialCount: 0,
          ),
        ],
      );
      LearningCategory? openedCategory;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: LearningPage(
                api: api,
                onOpenLetters: (category) => openedCategory = category,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lihat Huruf'));
      await tester.tap(find.text('Lihat Huruf'));

      expect(openedCategory?.id, 8);
    });

    testWidgets('keeps Kenali Huruf available when category loading fails', (
      tester,
    ) async {
      final api = _FakeLearningApi(failCategories: true);
      LearningCategory? openedCategory;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: LearningPage(
                api: api,
                onOpenLetters: (category) => openedCategory = category,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kategori belajar belum dapat dimuat.'), findsOneWidget);
      final button = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Lihat Huruf'),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(button.onPressed, isNotNull);
      await tester.ensureVisible(find.text('Lihat Huruf'));
      await tester.tap(find.text('Lihat Huruf'));
      expect(openedCategory, isNull);
    });
  });

  group('LetterLearningPage', () {
    testWidgets('loads published letters, selects Ba, and records opening', (
      tester,
    ) async {
      final api = _FakeLearningApi();
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: LetterLearningPage(
                api: api,
                categoryId: 1,
                onStartPractice: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Huruf Ba'), findsOneWidget);
      expect(find.text('Lihat Isyarat'), findsOneWidget);
      expect(find.text('Sumber belum tersedia.'), findsOneWidget);
      expect(api.openedMaterials, contains(2));
      expect(find.text('Media isyarat belum tersedia.'), findsOneWidget);
    });

    testWidgets(
      'groups all API letters and keeps additional forms selectable',
      (tester) async {
        final materials = List.generate(
          32,
          (index) => LearningMaterial(
            id: index + 1,
            categoryId: 1,
            title: 'Materi uji ${index + 1}',
            arabicText: '\u0627',
            displayOrder: index + 1,
          ),
        );
        final api = _FakeLearningApi(materials: materials);
        tester.view.physicalSize = const Size(1440, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: SingleChildScrollView(
                child: LetterLearningPage(
                  api: api,
                  categoryId: 1,
                  categoryName: 'Kenali Huruf',
                  onStartPractice: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Huruf dasar'), findsOneWidget);
        expect(find.text('Bentuk tambahan'), findsNothing);
        await tester.ensureVisible(find.text('Materi lainnya'));
        await tester.tap(find.text('Materi lainnya'));
        await tester.pumpAndSettle();

        expect(find.text('Bentuk tambahan'), findsOneWidget);
        expect(find.text('Materi uji 29'), findsOneWidget);
        await tester.ensureVisible(find.text('Materi uji 32'));
        await tester.tap(find.text('Materi uji 32'));
        await tester.pumpAndSettle();

        expect(api.openedMaterials, contains(32));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('selects the material ID requested by the home resume action', (
      tester,
    ) async {
      final api = _FakeLearningApi();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: LetterLearningPage(
                api: api,
                categoryId: 1,
                initialMaterialId: 1,
                onStartPractice: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Huruf Alif'), findsOneWidget);
      expect(api.openedMaterials, contains(1));
      expect(api.openedMaterials, isNot(contains(2)));
    });

    testWidgets('shows only references provided by the material API', (
      tester,
    ) async {
      final api = _FakeLearningApi(withReferences: true);
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: LetterLearningPage(
                api: api,
                categoryId: 1,
                onStartPractice: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sumber uji (LPMQ, 2022, hlm. 7)'), findsOneWidget);
      expect(find.text('Sumber belum tersedia.'), findsNothing);
    });

    testWidgets('shows an honest empty state when no published letters exist', (
      tester,
    ) async {
      final api = _FakeLearningApi(materials: const []);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: LetterLearningPage(
              api: api,
              categoryId: 1,
              onStartPractice: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Belum ada materi huruf yang diterbitkan.'),
        findsOneWidget,
      );
      expect(api.openedMaterials, isEmpty);
      expect(api.requestedCategoryIds, [1]);
    });

    testWidgets(
      'shows category empty state without requesting fake materials',
      (tester) async {
        final api = _FakeLearningApi();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: LetterLearningPage(
                api: api,
                categoryId: null,
                onStartPractice: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Kategori Kenali Huruf belum tersedia.'),
          findsOneWidget,
        );
        expect(api.requestedCategoryIds, isEmpty);
        expect(api.openedMaterials, isEmpty);
      },
    );

    testWidgets('marks a material complete only after API success', (
      tester,
    ) async {
      final api = _FakeLearningApi();
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: LetterLearningPage(
                api: api,
                categoryId: 1,
                onStartPractice: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tandai Sudah Dipelajari'));
      await tester.pumpAndSettle();

      expect(api.completedMaterials, [2]);
      expect(find.text('Materi ditandai sudah dipelajari.'), findsOneWidget);
      expect(find.text('Sudah Dipelajari'), findsOneWidget);
    });

    testWidgets('shows a retry state for an API failure', (tester) async {
      final api = _FakeLearningApi(failMaterials: true);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: LetterLearningPage(
              api: api,
              categoryId: 1,
              onStartPractice: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Materi huruf belum dapat dimuat.'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);
    });

    testWidgets('shows a retry action when published media cannot load', (
      tester,
    ) async {
      final api = _FakeLearningApi(withMedia: true);
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: LetterLearningPage(
                api: api,
                categoryId: 1,
                onStartPractice: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Media isyarat belum tersedia.'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);
      expect(
        tester
            .widget<InteractiveViewer>(find.byType(InteractiveViewer))
            .maxScale,
        4,
      );
    });
  });

  testWidgets(
    'shows all images and videos for the selected material in order',
    (tester) async {
      final api = _FakeLearningApi(
        mediaItems: const [
          LearningMedia(
            id: 30,
            filePath: '/api/material-media/file?id=30',
            mediaType: 'image',
          ),
          LearningMedia(
            id: 31,
            filePath: '/api/material-media/file?id=31',
            mediaType: 'video',
          ),
          LearningMedia(
            id: 32,
            filePath: '/api/material-media/file?id=32',
            mediaType: 'video',
          ),
        ],
      );
      tester.view.physicalSize = const Size(1440, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: LetterLearningPage(
                api: api,
                categoryId: 1,
                initialMaterialId: 2,
                onStartPractice: (_) {},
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
      final renderedIds = find
          .byWidgetPredicate(
            (widget) =>
                widget is Row &&
                widget.key is ValueKey &&
                (widget.key as ValueKey).value.toString().startsWith(
                  'learning-media-entry-',
                ),
          )
          .evaluate()
          .map((element) => (element.widget.key as ValueKey).value)
          .toList();
      expect(renderedIds, [
        'learning-media-entry-30',
        'learning-media-entry-31',
        'learning-media-entry-32',
      ]);
      expect(api.requestedMediaIds.toSet(), {30, 31, 32});
      expect(tester.takeException(), isNull);
    },
  );
}

class _FakeLearningApi implements LearningApi {
  _FakeLearningApi({
    List<LearningCategory>? categories,
    List<LearningMaterial>? materials,
    this.failCategories = false,
    this.failMaterials = false,
    this.withMedia = false,
    this.withReferences = false,
    this.mediaItems,
  }) : categories = categories ?? _testCategories,
       materials = materials ?? _testMaterials;

  final List<LearningCategory> categories;
  final bool failCategories;
  final bool failMaterials;
  final bool withMedia;
  final bool withReferences;
  final List<LearningMedia>? mediaItems;
  final List<int> openedMaterials = [];
  final List<int> completedMaterials = [];
  final List<int> requestedCategoryIds = [];
  final List<int> requestedMediaIds = [];
  final List<LearningMaterial> materials;
  static const _testMaterials = [
    LearningMaterial(
      id: 1,
      categoryId: 1,
      title: 'Huruf Alif',
      arabicText: 'ا',
      description: 'Contoh isi berasal dari fixture tes.',
      instruction: 'Petunjuk fixture tes.',
      displayOrder: 1,
    ),
    LearningMaterial(
      id: 2,
      categoryId: 1,
      title: 'Huruf Ba',
      arabicText: 'ب',
      description: 'Perhatikan contoh huruf pada fixture.',
      instruction: 'Petunjuk contoh fixture.',
      displayOrder: 2,
    ),
    LearningMaterial(
      id: 3,
      categoryId: 1,
      title: 'Huruf Ta',
      arabicText: 'ت',
      description: 'Contoh isi berasal dari fixture tes.',
      instruction: 'Petunjuk fixture tes.',
      displayOrder: 3,
    ),
  ];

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
    if (failCategories) {
      throw const LearningApiException('Tes gagal memuat kategori.');
    }
    return categories;
  }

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
    if (failMaterials) throw const LearningApiException('Tes gagal memuat.');
    requestedCategoryIds.add(categoryId);
    return materials;
  }

  @override
  Future<LearningMaterialDetail> getMaterialDetail(int materialId) async {
    final material = materials.firstWhere((item) => item.id == materialId);
    return LearningMaterialDetail(
      material: material,
      media:
          mediaItems ??
          (withMedia
              ? const [
                  LearningMedia(
                    id: 9,
                    filePath: '/api/material-media/file?id=9',
                    mediaType: 'image',
                    altText: 'Fixture test media',
                    isPrimary: true,
                  ),
                ]
              : const []),
      references: withReferences
          ? const [
              LearningReference(
                sourceTitle: 'Sumber uji',
                institution: 'LPMQ',
                publicationYear: 2022,
                pageNumber: '7',
              ),
            ]
          : const [],
    );
  }

  @override
  Future<String?> getMaterialProgress(int materialId) async => 'not_started';

  @override
  Future<void> markMaterialOpened(int materialId) async {
    openedMaterials.add(materialId);
  }

  @override
  Future<void> markMaterialCompleted(int materialId) async {
    completedMaterials.add(materialId);
  }

  @override
  Future<PracticeSession> startPracticeSession(int materialId) =>
      throw UnimplementedError();

  @override
  Future<void> endPracticeSession(int sessionId) async {}
}

const _testCategories = [
  LearningCategory(
    id: 1,
    name: 'Huruf Hijaiyah',
    slug: 'huruf-hijaiyah',
    displayOrder: 1,
    publishedMaterialCount: 3,
  ),
  LearningCategory(
    id: 2,
    name: 'Harakat',
    slug: 'harakat',
    displayOrder: 2,
    publishedMaterialCount: 0,
  ),
];
