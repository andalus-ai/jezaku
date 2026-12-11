import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/auth/models/auth_session.dart';
import 'package:jejaku/features/auth/screens/sign_in_screen.dart';
import 'package:jejaku/features/auth/services/auth_gateway.dart';
import 'package:jejaku/features/auth/states/auth_providers.dart';
import 'package:jejaku/features/auth/widgets/account_settings_tile.dart';
import 'package:jejaku/l10n/app_localizations_en.dart';
import 'package:jejaku/l10n/app_localizations_id.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

final _session = AuthSession(
  sessionId: 'sess-1',
  userId: 'user-1',
  accessToken: 'access-1',
  refreshToken: 'refresh-1',
  expiresAt: DateTime.utc(2999),
);

class _NoGateway implements AuthGateway {
  @override
  bool get isAvailable => true;

  @override
  Future<AuthSession> signIn({
    required String identifier,
    required String password,
  }) async =>
      _session;

  @override
  Future<AuthSession> refresh(AuthSession session) async =>
      throw const AuthFailure(AuthFailureReason.sessionRejected);

  @override
  Future<void> signOut(AuthSession session) async {}
}

Future<void> _pumpSignIn(WidgetTester tester, {Locale? locale}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [authGatewayProvider.overrideWithValue(_NoGateway())],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appSupportedLocales,
        home: const SignInScreen(),
      ),
    ),
  );
}

Map<String, dynamic> _arb(String name) =>
    jsonDecode(File('lib/l10n/$name.arb').readAsStringSync())
        as Map<String, dynamic>;

Set<String> _messageKeys(Map<String, dynamic> arb) =>
    arb.keys.where((k) => !k.startsWith('@')).toSet();

void main() {
  group('translation files', () {
    test('Indonesian has exactly the keys of the English template', () {
      final en = _messageKeys(_arb('app_en'));
      final id = _messageKeys(_arb('app_id'));

      expect(id.difference(en), isEmpty, reason: 'keys only in Indonesian');
      expect(en.difference(id), isEmpty, reason: 'keys not yet translated');
    });

    test('no translation is left empty', () {
      for (final file in ['app_en', 'app_id']) {
        final arb = _arb(file);
        for (final key in _messageKeys(arb)) {
          expect((arb[key] as String).trim(), isNotEmpty, reason: '$file/$key');
        }
      }
    });
  });

  group('sign-in screen', () {
    testWidgets('speaks English by default', (tester) async {
      await _pumpSignIn(tester);

      expect(find.text('Sign in to Jezaku'), findsOneWidget);
      expect(find.text('Email or username'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);
    });

    testWidgets('speaks Indonesian on an Indonesian device', (tester) async {
      await _pumpSignIn(tester, locale: const Locale('id'));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Jezaku'), findsOneWidget);
      expect(find.text('Email atau nama pengguna'), findsOneWidget);
      expect(find.text('Kata sandi'), findsOneWidget);
      expect(find.text('Masuk'), findsOneWidget);
      expect(find.text('Sign in to Jezaku'), findsNothing);
    });

    testWidgets('the missing-input and show-password texts follow the language',
        (tester) async {
      await _pumpSignIn(tester, locale: const Locale('id'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('sign_in_submit')));
      await tester.pump();
      expect(
        find.text('Masukkan email atau nama pengguna dan kata sandi Anda.'),
        findsOneWidget,
      );
      expect(find.byTooltip('Tampilkan kata sandi'), findsOneWidget);
    });

    testWidgets('another device language falls back to English',
        (tester) async {
      await _pumpSignIn(tester, locale: const Locale('fr'));
      await tester.pumpAndSettle();

      expect(find.text('Sign in to Jezaku'), findsOneWidget);
    });

    testWidgets('a bare MaterialApp without delegates still shows English',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authGatewayProvider.overrideWithValue(_NoGateway())],
          child: const MaterialApp(home: SignInScreen()),
        ),
      );

      expect(find.text('Sign in to Jezaku'), findsOneWidget);
    });
  });

  group('authFailureMessage', () {
    test('every reason has a message in both languages', () {
      final en = AppLocalizationsEn();
      final id = AppLocalizationsId();
      for (final reason in AuthFailureReason.values) {
        final english = authFailureMessage(en, reason);
        final indonesian = authFailureMessage(id, reason);
        expect(english, isNotEmpty);
        expect(indonesian, isNotEmpty);
        expect(indonesian, isNot(english));
      }
    });
  });

  group('account tile', () {
    testWidgets('the sign-out dialog speaks Indonesian', (tester) async {
      final container = ProviderContainer(
        overrides: [authGatewayProvider.overrideWithValue(_NoGateway())],
      );
      addTearDown(container.dispose);
      await container
          .read(authControllerProvider.notifier)
          .signIn(identifier: 'ibuk', password: 'secret');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('id'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: appSupportedLocales,
            home: const Scaffold(body: AccountSettingsTile()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sudah masuk'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('account_tile')));
      await tester.pumpAndSettle();

      expect(find.text('Keluar?'), findsOneWidget);
      expect(find.text('Batal'), findsOneWidget);
      expect(find.text('Keluar'), findsOneWidget);
    });
  });
}
