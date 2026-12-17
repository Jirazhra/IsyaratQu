import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/admin_dashboard_api.dart';
import 'package:isyaratqu_frontend/app/layout/app_web_shell.dart';
import 'package:isyaratqu_frontend/app/pages/admin_dashboard_page.dart';
import 'package:isyaratqu_frontend/shared/widgets/app_sidebar.dart';

class _FakeAdminDashboardApi implements AdminDashboardApi {
  _FakeAdminDashboardApi(this.data);

  final AdminDashboardData? data;
  Object? error;
  int calls = 0;

  @override
  Future<AdminDashboardData> getDashboard() async {
    calls++;
    if (error != null) throw error!;
    return data!;
  }
}

void main() {
  const dashboardData = AdminDashboardData(
    totalMaterials: 24,
    totalQuizzes: 12,
    totalLearners: 128,
    totalPracticeSessions: 356,
    recentMaterials: [
      AdminRecentMaterial(
        id: 24,
        title: 'Pengenalan Huruf Ba',
        categoryName: 'Tahap 1',
        publicationStatus: 'draft',
        contentVersion: 2,
        updatedAt: '2026-12-16 10:00:00',
      ),
    ],
  );

  testWidgets('dashboard displays database summary and recent materials', (
    tester,
  ) async {
    final api = _FakeAdminDashboardApi(dashboardData);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdminDashboardPage(
              api: api,
              onManageMaterials: () {},
              onManageQuizzes: () {},
              onViewReports: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ringkasan Belajar'), findsOneWidget);
    expect(find.text('24'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('128'), findsOneWidget);
    expect(find.text('356'), findsOneWidget);
    expect(find.text('Pengenalan Huruf Ba'), findsOneWidget);
    expect(find.text('Tidak Tersedia'), findsOneWidget);
  });

  for (final viewport in <Size>[const Size(1440, 900), const Size(390, 844)]) {
    testWidgets('admin dashboard fits ${viewport.width.toInt()}px viewport', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = viewport;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: AppWebShell.admin(
            activeDestination: AppSidebarDestination.adminDashboard,
            onDestinationSelected: (_) {},
            logoutCallback: () {},
            header: const AdminDashboardPageHeader(),
            profileControl: const _AdminIdentityFixture(),
            child: AdminDashboardPage(
              api: _FakeAdminDashboardApi(dashboardData),
              onManageMaterials: () {},
              onManageQuizzes: () {},
              onViewReports: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Dashboard Admin'), findsOneWidget);
      expect(find.text('Pengenalan Huruf Ba'), findsOneWidget);
      expect(find.text('Akses Cepat'), findsOneWidget);
      final profileRect = tester.getRect(
        find.byKey(const ValueKey('admin-profile-control')),
      );
      expect(profileRect.top, lessThan(100));
      expect(profileRect.right, lessThan(viewport.width - 30));
    });
  }

  testWidgets('dashboard error state offers retry without fake data', (
    tester,
  ) async {
    final api = _FakeAdminDashboardApi(null)
      ..error = const AdminDashboardApiException('Server belum aktif.');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdminDashboardPage(
              api: api,
              onManageMaterials: () {},
              onManageQuizzes: () {},
              onViewReports: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dashboard belum dapat dimuat'), findsOneWidget);
    expect(find.text('Server belum aktif.'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
    expect(find.text('24'), findsNothing);
  });

  testWidgets('quick access actions invoke their route callbacks', (
    tester,
  ) async {
    var materialsOpened = false;
    var quizzesOpened = false;
    var reportsOpened = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdminDashboardPage(
              api: _FakeAdminDashboardApi(dashboardData),
              onManageMaterials: () => materialsOpened = true,
              onManageQuizzes: () => quizzesOpened = true,
              onViewReports: () => reportsOpened = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Tambah Materi'));
    await tester.tap(find.text('Tambah Materi'));
    expect(materialsOpened, isTrue);

    await tester.ensureVisible(find.text('Kelola Soal Kuis'));
    await tester.tap(find.text('Kelola Soal Kuis'));
    expect(quizzesOpened, isTrue);

    await tester.ensureVisible(find.text('Lihat Laporan Progres'));
    await tester.tap(find.text('Lihat Laporan Progres'));
    expect(reportsOpened, isTrue);
  });
}

class _AdminIdentityFixture extends StatelessWidget {
  const _AdminIdentityFixture();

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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircleAvatar(child: Text('A')),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Administrator IsyaratQu Project',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
