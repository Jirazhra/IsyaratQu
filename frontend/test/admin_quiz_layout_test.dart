import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/admin_management_api.dart';
import 'package:isyaratqu_frontend/app/auth/api_transport.dart';
import 'package:isyaratqu_frontend/app/layout/app_web_shell.dart';
import 'package:isyaratqu_frontend/app/pages/admin_management_pages.dart';
import 'package:isyaratqu_frontend/shared/widgets/app_sidebar.dart';

class _QuizLayoutTransport implements ApiTransport {
  @override
  Future<ApiTransportResponse> send({
    required Uri uri,
    required String method,
    Map<String, Object?>? body,
    String? bearerToken,
  }) async {
    final key = switch (uri.path) {
      '/api/admin/categories' => 'categories',
      '/api/admin/materials' => 'materials',
      '/api/admin/users' => 'users',
      _ => 'quizzes',
    };
    return ApiTransportResponse(
      statusCode: 200,
      body: jsonEncode({
        'success': true,
        'data': {key: <Object>[]},
      }),
    );
  }
}

void main() {
  for (final viewport in <Size>[
    const Size(1440, 900),
    const Size(768, 1024),
    const Size(390, 844),
  ]) {
    testWidgets(
      'quiz management fits ${viewport.width.toInt()}px admin layout',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = viewport;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final api = AdminManagementApiClient(
          accessToken: () => 'test-admin-token',
          transport: _QuizLayoutTransport(),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: AppWebShell.admin(
              activeDestination: AppSidebarDestination.quizzes,
              onDestinationSelected: (_) {},
              logoutCallback: () {},
              header: const SizedBox.shrink(),
              profileControl: const _AdminProfileFixture(),
              child: AdminQuizzesPage(api: api),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Kelola Kuis'), findsOneWidget);
        expect(find.text('Tambah Kuis'), findsOneWidget);
        expect(find.text('Cari judul kuis'), findsOneWidget);
        expect(find.text('Semua Tahap'), findsWidgets);
        expect(find.text('Semua Status'), findsWidgets);
        expect(
          find.text('Belum ada kuis yang sesuai dengan pencarian atau filter.'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('admin-binding-gutter')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('admin-profile-control')),
            matching: find.text('Admin'),
          ),
          findsOneWidget,
        );
        final profileRect = tester.getRect(
          find.byKey(const ValueKey('admin-profile-control')),
        );
        expect(profileRect.top, lessThan(100));
        expect(profileRect.right, lessThan(viewport.width - 30));
      },
    );

    testWidgets(
      'material filters fit ${viewport.width.toInt()}px admin layout',
      (tester) async {
        await _pumpAdminPage(
          tester,
          viewport,
          AppSidebarDestination.materials,
          AdminMaterialsPage(api: _api()),
          heading: 'Kelola Materi',
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Kelola Materi'), findsOneWidget);
        expect(find.text('Cari judul materi'), findsOneWidget);
        expect(find.text('Tambah Materi'), findsOneWidget);
      },
    );

    testWidgets('user filters fit ${viewport.width.toInt()}px admin layout', (
      tester,
    ) async {
      await _pumpAdminPage(
        tester,
        viewport,
        AppSidebarDestination.users,
        AdminUsersPage(api: _api()),
        heading: 'Kelola Pengguna',
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Kelola Pengguna'), findsOneWidget);
      expect(find.text('Cari nama atau nama pengguna'), findsOneWidget);
      expect(find.text('Semua Status'), findsWidgets);
    });

    testWidgets(
      'progress reports fit ${viewport.width.toInt()}px admin layout',
      (tester) async {
        await _pumpAdminPage(
          tester,
          viewport,
          AppSidebarDestination.progressReports,
          AdminReportsPage(api: _api()),
          heading: 'Laporan Progres',
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Laporan Progres'), findsWidgets);
        expect(find.text('Cari pengguna'), findsOneWidget);
        expect(find.text('Seluruh waktu'), findsOneWidget);
      },
    );
  }
}

AdminManagementApiClient _api() => AdminManagementApiClient(
  accessToken: () => 'test-admin-token',
  transport: _QuizLayoutTransport(),
);

Future<void> _pumpAdminPage(
  WidgetTester tester,
  Size viewport,
  AppSidebarDestination destination,
  Widget page, {
  required String heading,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = viewport;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: AppWebShell.admin(
        activeDestination: destination,
        onDestinationSelected: (_) {},
        logoutCallback: () {},
        header: const SizedBox.shrink(),
        profileControl: const _AdminProfileFixture(),
        child: page,
      ),
    ),
  );
  await tester.pumpAndSettle();

  final profileRect = tester.getRect(
    find.byKey(const ValueKey('admin-profile-control')),
  );
  expect(profileRect.top, lessThan(100));
  expect(profileRect.right, lessThan(viewport.width - 30));
  final headingRect = tester.getRect(find.text(heading).last);
  expect(profileRect.top, lessThan(headingRect.top));
}

class _AdminProfileFixture extends StatelessWidget {
  const _AdminProfileFixture();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('admin-profile-control'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE0E9F2)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(child: Text('A')),
          SizedBox(width: 8),
          Text('Admin'),
        ],
      ),
    );
  }
}
