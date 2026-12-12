import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/states/sample_data_provider.dart';
import 'package:jejaku/features/settings/screens/privacy_safety_screen.dart';
import 'package:jejaku/features/settings/states/settings_providers.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  Locale? locale,
  List<String> blocked = const [],
  bool privateByDefault = false,
}) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  // An honest empty block list, as a shipped build starts with.
  final container = ProviderContainer(
    overrides: [sampleDataEnabledProvider.overrideWithValue(false)],
  );
  addTearDown(container.dispose);
  final settings = container.read(appSettingsProvider.notifier);
  for (final account in blocked) {
    settings.blockAccount(account);
  }
  settings.setPrivateByDefault(privateByDefault);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appSupportedLocales,
        home: const PrivacySafetyScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('shows the empty block list in English by default',
      (tester) async {
    await _pump(tester);

    expect(find.text('Privacy and safety'), findsOneWidget);
    expect(find.text('Precise location sharing'), findsOneWidget);
    expect(find.text('No blocked accounts'), findsOneWidget);
    expect(find.text('New memories start public'), findsOneWidget);
  });

  testWidgets('speaks Indonesian on an Indonesian device', (tester) async {
    await _pump(
      tester,
      locale: const Locale('id'),
      privateByDefault: true,
    );

    expect(find.text('Privasi dan keamanan'), findsOneWidget);
    expect(find.text('Berbagi lokasi presisi'), findsOneWidget);
    expect(find.text('Tidak ada akun yang diblokir'), findsOneWidget);
    expect(find.text('Kenangan baru dimulai sebagai pribadi'), findsOneWidget);
    expect(find.text('Privacy and safety'), findsNothing);
  });

  testWidgets('unblocking an account confirms it in the device language',
      (tester) async {
    final container = await _pump(
      tester,
      locale: const Locale('id'),
      blocked: ['Spam Mapper'],
    );

    expect(find.text('Spam Mapper'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('unblock_account_spam_mapper')));
    await tester.pump();

    expect(find.text('Spam Mapper tidak lagi diblokir.'), findsOneWidget);
    expect(container.read(appSettingsProvider).blockedAccounts, isEmpty);
    expect(find.text('Tidak ada akun yang diblokir'), findsOneWidget);
  });
}
