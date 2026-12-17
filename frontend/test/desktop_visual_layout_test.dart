import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/auth/auth_api.dart';
import 'package:isyaratqu_frontend/app/pages/auth_illustration_panel.dart';
import 'package:isyaratqu_frontend/app/routing/app_routes.dart';
import 'package:isyaratqu_frontend/main.dart';
import 'package:isyaratqu_frontend/shared/widgets/app_button.dart';

class _LayoutAuthApi implements AuthApi {
  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<RegistrationReceipt> register({
    required String displayName,
    required String username,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<AuthUser> currentUser() async => const AuthUser(
    id: 1,
    username: 'layout-test',
    displayName: 'Layout Test',
    roles: ['learner', 'admin'],
  );

  @override
  Future<void> logout() async {}
}

void main() {
  const desktopViewports = [Size(1366, 768), Size(1440, 900), Size(1920, 1080)];

  testWidgets('welcome and registration fit desktop viewports without scroll', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final viewport in desktopViewports) {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        IsyaratQuApp(key: ValueKey(viewport), authApi: _LayoutAuthApi()),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(Scrollbar), findsNothing);
      final heroIllustration = find.byType(Image);
      expect(heroIllustration, findsNWidgets(2));
      expect(
        _isInside(tester.getRect(heroIllustration.last), viewport),
        isTrue,
      );
      expect(
        _isInside(tester.getRect(find.byType(AppButton)), viewport),
        isTrue,
      );
      final welcomeButton = tester.getRect(find.byType(AppButton));
      expect(welcomeButton.center.dx, lessThan(viewport.width / 2));
      expect(welcomeButton.width, closeTo(370, 1));
      final welcomeLoginLink = tester.getRect(find.text('Masuk'));
      expect(welcomeLoginLink.top, greaterThanOrEqualTo(welcomeButton.bottom));
      expect(welcomeLoginLink.top - welcomeButton.bottom, lessThan(32));
      expect(tester.takeException(), isNull);
      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .pushNamed(AppRoutes.register),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(Scrollbar), findsNothing);
      expect(find.text('Buat Akun Kamu Yuk!'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(
        _isInside(tester.getRect(find.byType(AuthIllustrationPanel)), viewport),
        isTrue,
      );
      final illustrationRect = tester.getRect(
        find.byType(AuthIllustrationPanel),
      );
      final formRect = tester.getRect(find.byType(Form));
      expect(_isInside(formRect, viewport), isTrue);
      expect(illustrationRect.overlaps(formRect), isFalse);
      for (var index = 0; index < 4; index++) {
        expect(
          _isInside(
            tester.getRect(find.byType(TextFormField).at(index)),
            viewport,
          ),
          isTrue,
        );
      }
      expect(
        _isInside(tester.getRect(find.byType(AppButton)), viewport),
        isTrue,
      );
      expect(
        tester.getRect(find.byType(AppButton)).height,
        greaterThanOrEqualTo(44),
      );
      await tester.tap(find.text('Daftar').first);
      await tester.pumpAndSettle();
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(Scrollbar), findsNothing);
      expect(
        _isInside(tester.getRect(find.byType(AppButton)), viewport),
        isTrue,
      );
      expect(
        tester.getRect(find.byType(AppButton)).height,
        greaterThanOrEqualTo(44),
      );
      for (var index = 0; index < 4; index++) {
        expect(
          _isInside(
            tester.getRect(find.byType(TextFormField).at(index)),
            viewport,
          ),
          isTrue,
        );
      }
      expect(tester.takeException(), isNull);

      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(Scrollbar), findsNothing);
      expect(tester.takeException(), isNull);
      final loginCard = tester.getRect(find.byType(Form));
      expect(_isInside(loginCard, viewport), isTrue);
      expect(loginCard.height, greaterThan(0));
      expect(
        _isInside(tester.getRect(find.byType(AppButton)), viewport),
        isTrue,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byType(AppButton)).height,
        greaterThanOrEqualTo(44),
      );
      await tester.tap(find.text('Masuk').first);
      await tester.pumpAndSettle();
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(Scrollbar), findsNothing);
      expect(
        _isInside(tester.getRect(find.byType(AppButton)), viewport),
        isTrue,
      );
    }
  });

  testWidgets('debug banner is disabled on public and role routes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(IsyaratQuApp(authApi: _LayoutAuthApi()));
    await tester.pumpAndSettle();

    for (final route in [
      AppRoutes.welcome,
      AppRoutes.login,
      AppRoutes.register,
      AppRoutes.learnerHome,
      AppRoutes.adminDashboard,
    ]) {
      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .pushNamedAndRemoveUntil(route, (_) => false),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Banner), findsNothing, reason: route);
      expect(tester.takeException(), isNull, reason: route);
    }
  });
}

bool _isInside(Rect rect, Size viewport) {
  return rect.left >= 0 &&
      rect.top >= 0 &&
      rect.right <= viewport.width &&
      rect.bottom <= viewport.height;
}
