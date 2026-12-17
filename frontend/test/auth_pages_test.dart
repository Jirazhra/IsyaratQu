import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/pages/auth_page_background.dart';
import 'package:isyaratqu_frontend/app/pages/auth_page_widgets.dart';
import 'package:isyaratqu_frontend/app/auth/auth_api.dart';
import 'package:isyaratqu_frontend/app/pages/login_page.dart';
import 'package:isyaratqu_frontend/app/pages/registration_page.dart';
import 'package:isyaratqu_frontend/core/theme/app_gradients.dart';
import 'package:isyaratqu_frontend/shared/widgets/app_button.dart';

class _FakeAuthApi implements AuthApi {
  AuthSession? loginResult;
  RegistrationReceipt? registrationResult;
  AuthApiException? failure;
  Completer<AuthSession>? pendingLogin;
  int loginCalls = 0;
  int registrationCalls = 0;

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    loginCalls++;
    if (failure != null) throw failure!;
    if (pendingLogin != null) return pendingLogin!.future;
    return loginResult!;
  }

  @override
  Future<RegistrationReceipt> register({
    required String displayName,
    required String username,
    required String password,
  }) async {
    registrationCalls++;
    if (failure != null) throw failure!;
    return registrationResult!;
  }

  @override
  Future<AuthUser> currentUser() => throw UnimplementedError();

  @override
  Future<void> logout() => throw UnimplementedError();
}

Future<void> _pumpWide(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('login uses the approved full-page visual layers', (
    tester,
  ) async {
    final api = _FakeAuthApi();
    await _pumpWide(
      tester,
      LoginPage(
        api: api,
        onBack: () {},
        onRegister: () {},
        onAuthenticated: (_) {},
      ),
    );

    expect(find.byType(AuthPageBackground), findsOneWidget);
    expect(find.byIcon(Icons.person_outline), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).gradient ==
                AppGradients.authBackground,
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/character/ikon/Aventura · buku di taman.png',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('login validates required fields before calling the API', (
    tester,
  ) async {
    final api = _FakeAuthApi();
    await _pumpWide(
      tester,
      LoginPage(
        api: api,
        onBack: () {},
        onRegister: () {},
        onAuthenticated: (_) {},
      ),
    );

    await tester.ensureVisible(find.text('Masuk').first);
    await tester.tap(find.text('Masuk').first);
    await tester.pumpAndSettle();

    expect(find.text('Nama pengguna perlu diisi.'), findsOneWidget);
    expect(find.text('Kata sandi perlu diisi.'), findsOneWidget);
    expect(api.loginCalls, 0);
  });

  testWidgets('registration checks password confirmation before the API', (
    tester,
  ) async {
    final api = _FakeAuthApi();
    await _pumpWide(
      tester,
      RegistrationPage(
        api: api,
        onLogin: () {},
        onBack: () {},
        onRegistered: (_) {},
      ),
    );

    await tester.enterText(find.bySemanticsLabel('Nama Tampilan'), 'Naya');
    await tester.enterText(find.bySemanticsLabel('Nama Pengguna'), 'naya_1');
    await tester.enterText(find.bySemanticsLabel('Kata Sandi'), 'secret123');
    await tester.enterText(
      find.bySemanticsLabel('Konfirmasi Kata Sandi'),
      'different123',
    );
    await tester.ensureVisible(find.text('Daftar').first);
    await tester.tap(find.text('Daftar').first);
    await tester.pumpAndSettle();

    expect(find.text('Kata sandi belum sama.'), findsOneWidget);
    expect(api.registrationCalls, 0);
  });

  testWidgets('registration applies the approved desktop composition', (
    tester,
  ) async {
    final api = _FakeAuthApi();
    await _pumpWide(
      tester,
      RegistrationPage(
        api: api,
        onLogin: () {},
        onBack: () {},
        onRegistered: (_) {},
      ),
    );

    expect(find.byType(AuthPageBackground), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).gradient ==
                AppGradients.authBackground,
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.person_outline), findsNWidgets(2));
    expect(find.byIcon(Icons.lock_outline), findsNWidgets(2));
    expect(find.byType(AuthBackButton), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/character/ikon/Stiker buku · aksen kuis.jpg',
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<AppButton>(find.byType(AppButton)).variant,
      AppButtonVariant.login,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('login failure is visible and does not invoke success callback', (
    tester,
  ) async {
    final api = _FakeAuthApi()
      ..failure = const AuthApiException('Akun tidak dapat masuk.');
    var authenticated = false;
    await _pumpWide(
      tester,
      LoginPage(
        api: api,
        onBack: () {},
        onRegister: () {},
        onAuthenticated: (_) => authenticated = true,
      ),
    );

    await tester.enterText(find.bySemanticsLabel('Nama Pengguna'), 'naya_1');
    await tester.enterText(find.bySemanticsLabel('Kata Sandi'), 'secret123');
    await tester.ensureVisible(find.text('Masuk').first);
    await tester.tap(find.text('Masuk').first);
    await tester.pumpAndSettle();

    expect(find.text('Akun tidak dapat masuk.'), findsOneWidget);
    expect(authenticated, isFalse);
    expect(api.loginCalls, 1);
  });

  testWidgets('login shows loading and prevents duplicate submissions', (
    tester,
  ) async {
    final api = _FakeAuthApi()..pendingLogin = Completer<AuthSession>();
    await _pumpWide(
      tester,
      LoginPage(
        api: api,
        onBack: () {},
        onRegister: () {},
        onAuthenticated: (_) {},
      ),
    );
    await tester.enterText(find.bySemanticsLabel('Nama Pengguna'), 'naya_1');
    await tester.enterText(find.bySemanticsLabel('Kata Sandi'), 'secret123');
    await tester.ensureVisible(find.text('Masuk').first);
    await tester.tap(find.text('Masuk').first);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(api.loginCalls, 1);
    expect(
      tester.widget<ElevatedButton>(find.byType(ElevatedButton).last).onPressed,
      isNull,
    );
    expect(api.loginCalls, 1);

    api.pendingLogin!.complete(
      AuthSession(
        user: const AuthUser(
          id: 1,
          username: 'naya_1',
          displayName: 'Naya',
          roles: ['learner'],
        ),
        accessToken: List.filled(64, 'c').join(),
        expiresAt: DateTime.utc(2026, 12, 15),
      ),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('registration reports success only from its completed result', (
    tester,
  ) async {
    final api = _FakeAuthApi()
      ..registrationResult = const RegistrationReceipt(
        displayName: 'Naya',
        message: 'Akun berhasil dibuat.',
      );
    RegistrationReceipt? received;
    await _pumpWide(
      tester,
      RegistrationPage(
        api: api,
        onLogin: () {},
        onBack: () {},
        onRegistered: (receipt) => received = receipt,
      ),
    );

    await tester.enterText(find.bySemanticsLabel('Nama Tampilan'), 'Naya');
    await tester.enterText(find.bySemanticsLabel('Nama Pengguna'), 'naya_1');
    await tester.enterText(find.bySemanticsLabel('Kata Sandi'), 'secret123');
    await tester.enterText(
      find.bySemanticsLabel('Konfirmasi Kata Sandi'),
      'secret123',
    );
    await tester.ensureVisible(find.text('Daftar').first);
    await tester.tap(find.text('Daftar').first);
    await tester.pumpAndSettle();

    expect(api.registrationCalls, 1);
    expect(received?.message, 'Akun berhasil dibuat.');
  });
}
