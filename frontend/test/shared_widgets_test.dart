import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:isyaratqu_frontend/core/theme/app_colors.dart';
import 'package:isyaratqu_frontend/core/theme/app_gradients.dart';
import 'package:isyaratqu_frontend/core/theme/app_radius.dart';
import 'package:isyaratqu_frontend/core/theme/app_theme.dart';
import 'package:isyaratqu_frontend/shared/widgets/app_button.dart';
import 'package:isyaratqu_frontend/shared/widgets/app_card.dart';
import 'package:isyaratqu_frontend/shared/widgets/app_dialog.dart';
import 'package:isyaratqu_frontend/shared/widgets/app_help_overlay.dart';
import 'package:isyaratqu_frontend/shared/widgets/app_progress_indicator.dart';
import 'package:isyaratqu_frontend/shared/widgets/app_sidebar.dart';
import 'package:isyaratqu_frontend/shared/widgets/app_text_field.dart';

void main() {
  group('AppButton', () {
    testWidgets('renders variants and calls their callbacks', (tester) async {
      final actions = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppButton(
                  label: 'Masuk',
                  variant: AppButtonVariant.login,
                  onPressed: () => actions.add('login'),
                ),
                AppButton(
                  label: 'Mulai Belajar',
                  onPressed: () => actions.add('primary'),
                ),
                AppButton(
                  label: 'Kembali',
                  variant: AppButtonVariant.secondary,
                  onPressed: () => actions.add('secondary'),
                ),
              ],
            ),
          ),
        ),
      );

      final login = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Masuk'),
          matching: find.byType(ElevatedButton),
        ),
      );
      final loginShape =
          login.style!.shape!.resolve({})! as RoundedRectangleBorder;
      expect(loginShape.borderRadius, BorderRadius.circular(AppRadius.capsule));
      expect(
        tester
            .widget<DecoratedBox>(
              find
                  .ancestor(
                    of: find.text('Masuk'),
                    matching: find.byWidgetPredicate(
                      (widget) =>
                          widget is DecoratedBox &&
                          widget.decoration is BoxDecoration &&
                          (widget.decoration as BoxDecoration).gradient ==
                              AppGradients.primaryAction,
                    ),
                  )
                  .first,
            )
            .decoration,
        BoxDecoration(
          gradient: AppGradients.primaryAction,
          borderRadius: BorderRadius.circular(AppRadius.capsule),
        ),
      );

      final primary = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Mulai Belajar'),
          matching: find.byType(ElevatedButton),
        ),
      );
      final primaryShape =
          primary.style!.shape!.resolve({})! as RoundedRectangleBorder;
      expect(
        primaryShape.borderRadius,
        BorderRadius.circular(AppRadius.button),
      );
      expect(
        find.ancestor(
          of: find.text('Mulai Belajar'),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).gradient ==
                    AppGradients.primaryAction,
          ),
        ),
        findsOneWidget,
      );

      expect(find.byType(OutlinedButton), findsOneWidget);
      await tester.tap(find.text('Masuk'));
      await tester.tap(find.text('Mulai Belajar'));
      await tester.tap(find.text('Kembali'));
      expect(actions, ['login', 'primary', 'secondary']);
    });

    testWidgets('scales long labels to fit constrained action buttons', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SizedBox(
              width: 248,
              child: AppButton(
                label: 'Lanjutkan Belajar',
                trailingIcon: Icons.arrow_forward,
                onPressed: () {},
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('loading state disables action and exposes progress', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: AppButton(
              label: 'Memproses',
              isLoading: true,
              onPressed: () {},
            ),
          ),
        ),
      );

      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNull);
      final disabledSurface = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: find.text('Memproses'),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is DecoratedBox &&
                    widget.decoration is BoxDecoration &&
                    (widget.decoration as BoxDecoration).color ==
                        AppColors.disabledAction,
              ),
            )
            .first,
      );
      expect(
        (disabledSurface.decoration as BoxDecoration).color,
        AppColors.disabledAction,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final semanticsLabel = tester
          .getSemantics(find.byType(ElevatedButton))
          .getSemanticsData()
          .label;
      expect(semanticsLabel, contains('Memuat'));
      expect(semanticsLabel, contains('Memproses'));
      semantics.dispose();
    });
  });

  group('AppTextField', () {
    testWidgets('shows validation errors and toggles password visibility', (
      tester,
    ) async {
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppTextField(
                    label: 'Nama Pengguna',
                    hintText: 'Masukkan nama pengguna',
                    validator: (value) => value == null || value.isEmpty
                        ? 'Nama perlu diisi.'
                        : null,
                  ),
                  const AppTextField(label: 'Kata Sandi', isPassword: true),
                ],
              ),
            ),
          ),
        ),
      );

      expect(formKey.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Nama perlu diisi.'), findsOneWidget);

      final passwordField = tester
          .widgetList<EditableText>(find.byType(EditableText))
          .last;
      expect(passwordField.obscureText, isTrue);

      await tester.tap(find.byTooltip('Tampilkan kata sandi'));
      await tester.pump();
      expect(
        tester
            .widgetList<EditableText>(find.byType(EditableText))
            .last
            .obscureText,
        isFalse,
      );
      expect(find.byTooltip('Sembunyikan kata sandi'), findsOneWidget);
    });

    testWidgets('disabled field cannot receive focus', (tester) async {
      final focusNode = FocusNode();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: AppTextField(
              label: 'Nama',
              enabled: false,
              focusNode: focusNode,
            ),
          ),
        ),
      );

      final field = tester.widget<TextFormField>(find.byType(TextFormField));
      expect(field.enabled, isFalse);
      expect(focusNode.hasFocus, isFalse);
      focusNode.dispose();
    });

    testWidgets('focus and validation use centralized input borders', (
      tester,
    ) async {
      final focusNode = FocusNode();
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Form(
              key: formKey,
              child: AppTextField(
                focusNode: focusNode,
                label: 'Nama',
                validator: (value) =>
                    value == null || value.isEmpty ? 'Nama perlu diisi.' : null,
              ),
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      final focusedDecorator = tester.widget<InputDecorator>(
        find.byType(InputDecorator),
      );
      expect(
        focusedDecorator.decoration.focusedBorder,
        AppTheme.light.inputDecorationTheme.focusedBorder,
      );

      formKey.currentState!.validate();
      await tester.pump();
      final errorDecorator = tester.widget<InputDecorator>(
        find.byType(InputDecorator),
      );
      expect(
        errorDecorator.decoration.errorBorder,
        AppTheme.light.inputDecorationTheme.errorBorder,
      );
      focusNode.dispose();
    });
  });

  group('AppCard', () {
    testWidgets(
      'renders neutral and learning-stage surfaces and handles taps',
      (tester) async {
        var tapped = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppCard(
                    onTap: () => tapped = true,
                    child: const Text('Netral'),
                  ),
                  for (final stage in AppLearningStage.values)
                    AppCard.learningStage(
                      stage: stage,
                      child: Text(stage.name),
                    ),
                ],
              ),
            ),
          ),
        );

        final cards = tester.widgetList<Card>(find.byType(Card)).toList();
        expect(cards, hasLength(5));
        expect(cards[0].color, AppColors.surface);
        expect(cards[1].color, AppColors.stageBlue);
        expect(cards[2].color, AppColors.stageYellow);
        expect(cards[3].color, AppColors.stageMint);
        expect(cards[4].color, AppColors.stageCoral);
        for (final card in cards) {
          expect(
            (card.shape! as RoundedRectangleBorder).borderRadius,
            BorderRadius.circular(AppRadius.card),
          );
          expect(
            (card.shape! as RoundedRectangleBorder).side.color,
            AppColors.border,
          );
        }

        await tester.tap(find.text('Netral'));
        expect(tapped, isTrue);
      },
    );
  });

  group('AppDialog', () {
    testWidgets('renders content and closes after an action', (tester) async {
      var confirmed = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => AppDialog.show<void>(
                  context: context,
                  title: const Text('Konfirmasi'),
                  content: const Text('Lanjutkan tindakan?'),
                  actions: [
                    TextButton(
                      onPressed: () {
                        confirmed = true;
                        Navigator.of(context, rootNavigator: true).pop();
                      },
                      child: const Text('Lanjutkan'),
                    ),
                  ],
                ),
                child: const Text('Buka dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka dialog'));
      await tester.pumpAndSettle();
      expect(find.text('Konfirmasi'), findsOneWidget);
      expect(find.text('Lanjutkan tindakan?'), findsOneWidget);

      await tester.tap(find.text('Lanjutkan'));
      await tester.pumpAndSettle();
      expect(confirmed, isTrue);
      expect(find.text('Konfirmasi'), findsNothing);
    });

    testWidgets('can be dismissed with Escape', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => AppDialog.show<void>(
                  context: context,
                  title: const Text('Bantuan standar'),
                  content: const Text('Isi dialog'),
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      expect(find.text('Bantuan standar'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Bantuan standar'), findsNothing);
    });
  });

  group('AppHelpOverlay', () {
    testWidgets('shows the Lumi home overlay over content and closes', (
      tester,
    ) async {
      var closed = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Stack(
              children: [
                const Center(child: Text('Konten halaman')),
                Align(
                  alignment: Alignment.bottomRight,
                  child: AppHelpOverlay.home(
                    title: 'Petunjuk Belajar',
                    message: 'Pilih satu tahap, lalu kembali kapan saja.',
                    onClose: () => closed = true,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Konten halaman'), findsOneWidget);
      expect(find.text('Petunjuk Belajar'), findsOneWidget);
      final popupDecoration = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: find.text('Petunjuk Belajar'),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is DecoratedBox &&
                    widget.decoration is BoxDecoration &&
                    (widget.decoration as BoxDecoration).border != null,
              ),
            )
            .first,
      );
      final popupStyle = popupDecoration.decoration as BoxDecoration;
      expect(popupStyle.gradient, AppGradients.helpOverlay);
      expect(popupStyle.border!.top.color, AppColors.cyanBlue);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName.endsWith('LuMimikir.png'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Tutup bantuan'));
      expect(closed, isTrue);
    });

    testWidgets('shows the Mimi learning overlay and action', (tester) async {
      var continued = false;
      var closed = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Stack(
              children: [
                const Center(child: Text('Tahap belajar')),
                Align(
                  alignment: Alignment.topRight,
                  child: AppHelpOverlay.learning(
                    title: 'Bingung mulai dari mana?',
                    message: 'Mulai dari Kenali Huruf.',
                    actionLabel: 'Oke, Mengerti',
                    actionCallback: () => continued = true,
                    onClose: () => closed = true,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Tahap belajar'), findsOneWidget);
      expect(find.text('Bingung mulai dari mana?'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName.endsWith('Mimimikir.png'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Oke, Mengerti'));
      expect(continued, isTrue);
      await tester.tap(find.byTooltip('Tutup bantuan'));
      expect(closed, isTrue);
    });

    testWidgets('is hidden when visibility is false', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AppHelpOverlay.home(
            title: 'Petunjuk',
            message: 'Pesan bantuan.',
            isVisible: false,
            onClose: () {},
          ),
        ),
      );

      expect(find.text('Petunjuk'), findsNothing);
    });
  });

  testWidgets('AppProgressIndicator exposes progress and its spoken value', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: AppProgressIndicator(
            value: 0.75,
            label: 'Kenali Huruf',
            valueLabel: '3 dari 4 materi selesai',
          ),
        ),
      ),
    );

    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.75,
    );
    expect(find.bySemanticsLabel('Kenali Huruf'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Kenali Huruf')).value,
      '3 dari 4 materi selesai',
    );
    semantics.dispose();
  });

  group('AppSidebar', () {
    testWidgets('learner sidebar shows its items and active selection', (
      tester,
    ) async {
      AppSidebarDestination? selected;
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Row(
              children: [
                AppSidebar.learner(
                  activeDestination: AppSidebarDestination.learning,
                  onDestinationSelected: (destination) =>
                      selected = destination,
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Belajar'), findsOneWidget);
      expect(find.text('Latihan'), findsOneWidget);
      expect(find.text('Progres'), findsOneWidget);
      final activeItem = find
          .ancestor(of: find.text('Belajar'), matching: find.byType(Material))
          .first;
      expect(tester.widget<Material>(activeItem).color, Colors.transparent);
      expect(
        find.ancestor(
          of: find.text('Belajar'),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).gradient ==
                    AppGradients.primaryAction,
          ),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(find.text('Belajar')).style!.color,
        AppColors.surface,
      );

      await tester.tap(find.text('Beranda'));
      expect(selected, AppSidebarDestination.home);
      semantics.dispose();
    });

    testWidgets('admin sidebar preserves its hierarchy and logout callback', (
      tester,
    ) async {
      AppSidebarDestination? selected;
      var loggedOut = false;
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Row(
              children: [
                AppSidebar.admin(
                  activeDestination: AppSidebarDestination.materials,
                  onDestinationSelected: (destination) =>
                      selected = destination,
                  logoutCallback: () => loggedOut = true,
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Materi'), findsOneWidget);
      expect(find.text('Kuis'), findsOneWidget);
      expect(find.text('Pengguna'), findsOneWidget);
      expect(find.text('Laporan Progres'), findsOneWidget);
      expect(find.text('Keluar'), findsOneWidget);
      final activeItem = find
          .ancestor(of: find.text('Materi'), matching: find.byType(Material))
          .first;
      expect(tester.widget<Material>(activeItem).color, Colors.transparent);
      expect(
        find.ancestor(
          of: find.text('Materi'),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).gradient ==
                    AppGradients.primaryAction,
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Kuis'));
      expect(selected, AppSidebarDestination.quizzes);
      await tester.tap(find.text('Keluar'));
      expect(loggedOut, isTrue);
      semantics.dispose();
    });
  });
}
