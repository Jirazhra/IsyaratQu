import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:isyaratqu_frontend/app/layout/app_web_shell.dart';
import 'package:isyaratqu_frontend/app/routing/app_routes.dart';
import 'package:isyaratqu_frontend/core/theme/app_theme.dart';
import 'package:isyaratqu_frontend/shared/widgets/app_sidebar.dart';

void main() {
  group('AppRoutes', () {
    test('defines unique paths and expected scopes', () {
      final locations = AppRoutes.definitions
          .map((definition) => definition.location)
          .toList();

      expect(locations.toSet(), hasLength(locations.length));
      expect(
        AppRoutes.definitionFor(AppRoutes.welcome)?.scope,
        AppRouteScope.public,
      );
      expect(
        AppRoutes.definitionFor(AppRoutes.learnerProfile)?.scope,
        AppRouteScope.learner,
      );
      for (final route in [
        AppRoutes.learnerQuizzes,
        AppRoutes.learnerQuizPlay,
        AppRoutes.learnerQuizResult,
      ]) {
        expect(AppRoutes.definitionFor(route)?.scope, AppRouteScope.learner);
        expect(
          AppRoutes.definitionFor(route)?.destination,
          AppSidebarDestination.practice,
        );
      }
      expect(
        AppRoutes.definitionFor(AppRoutes.adminDashboard)?.scope,
        AppRouteScope.admin,
      );
    });

    test('keeps navigation metadata aligned with sidebar destinations', () {
      expect(
        AppNavigationMetadata.learner
            .map((entry) => entry.destination)
            .toList(),
        [
          AppSidebarDestination.home,
          AppSidebarDestination.learning,
          AppSidebarDestination.practice,
          AppSidebarDestination.progress,
        ],
      );
      for (final entry in AppNavigationMetadata.learner) {
        final route = AppRoutes.definitionFor(entry.location);
        expect(route?.destination, entry.destination);
        expect(route?.scope, AppRouteScope.learner);
      }
      expect(
        AppNavigationMetadata.admin.map((entry) => entry.destination).toList(),
        [
          AppSidebarDestination.adminDashboard,
          AppSidebarDestination.materials,
          AppSidebarDestination.quizzes,
          AppSidebarDestination.users,
          AppSidebarDestination.progressReports,
        ],
      );
      for (final entry in AppNavigationMetadata.admin) {
        final route = AppRoutes.definitionFor(entry.location);
        expect(route?.destination, entry.destination);
        expect(route?.scope, AppRouteScope.admin);
      }
      expect(
        AppRoutes.definitionFor(AppRoutes.learnerProfile)?.destination,
        isNull,
      );
    });

    test('returns null for an unknown location', () {
      expect(AppRoutes.definitionFor('/unknown'), isNull);
    });
  });

  group('AppWebShell', () {
    testWidgets('renders learner shell slots and active sidebar state', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AppWebShell.learner(
            activeDestination: AppSidebarDestination.learning,
            onDestinationSelected: (_) {},
            header: const Text('Judul halaman'),
            profileControl: IconButton(
              onPressed: () {},
              tooltip: 'Profil',
              icon: const Icon(Icons.account_circle_outlined),
            ),
            child: const Text('Slot konten'),
          ),
        ),
      );

      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Belajar'), findsOneWidget);
      expect(find.text('Latihan'), findsOneWidget);
      expect(find.text('Progres'), findsOneWidget);
      expect(find.text('Judul halaman'), findsOneWidget);
      expect(find.text('Slot konten'), findsOneWidget);
      final selectedSemantics = tester.widget<Semantics>(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.label == 'Belajar',
        ),
      );
      expect(selectedSemantics.properties.selected, isTrue);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });

    testWidgets('renders the distinct admin navigation and logout callback', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var loggedOut = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AppWebShell.admin(
            activeDestination: AppSidebarDestination.materials,
            onDestinationSelected: (_) {},
            logoutCallback: () => loggedOut = true,
            header: const Text('Admin header'),
            profileControl: const Text('Admin profile'),
            child: const Text('Admin content slot'),
          ),
        ),
      );

      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Materi'), findsOneWidget);
      expect(find.text('Kuis'), findsOneWidget);
      expect(find.text('Pengguna'), findsOneWidget);
      expect(find.text('Laporan Progres'), findsOneWidget);
      expect(find.text('Admin header'), findsOneWidget);
      expect(find.text('Admin content slot'), findsOneWidget);

      await tester.tap(find.text('Keluar'));
      expect(loggedOut, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('fits supported desktop widths without layout overflow', (
      tester,
    ) async {
      for (final width in [1024.0, 1440.0]) {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: AppWebShell.learner(
              activeDestination: AppSidebarDestination.home,
              onDestinationSelected: (_) {},
              header: const Text('Header'),
              profileControl: const Text('Profile'),
              child: const SizedBox(height: 1200, child: Text('Long content')),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });
  });
}
