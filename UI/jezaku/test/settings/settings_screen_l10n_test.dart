import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/states/sample_data_provider.dart';
import 'package:jejaku/features/settings/screens/settings_screen.dart';
import 'package:jejaku/features/settings/states/settings_providers.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

Future<ProviderContainer> _pumpWithContainer(
  WidgetTester tester, {
  Locale? locale,
}) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(
    overrides: [sampleDataEnabledProvider.overrideWithValue(false)],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appSupportedLocales,
        home: const SettingsScreen(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return container;
}

Future<void> _pump(WidgetTester tester, {Locale? locale}) async {
  await _pumpWithContainer(tester, locale: locale);
}

void main() {
  testWidgets('settings are in English by default', (tester) async {
    await _pump(tester);

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Nearby notifications'), findsOneWidget);
    expect(find.text('Weekly guardian digest'), findsOneWidget);
    expect(
      find.text('Precise location on - Comments on - 0 blocked accounts'),
      findsOneWidget,
    );
  });

  testWidgets('settings are in Indonesian on an Indonesian device',
      (tester) async {
    await _pump(tester, locale: const Locale('id'));

    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.text('Notifikasi di sekitar'), findsOneWidget);
    expect(find.text('Ringkasan mingguan untuk wali'), findsOneWidget);
    expect(
      find.text('Lokasi presisi aktif - Komentar aktif - 0 akun diblokir'),
      findsOneWidget,
    );
    expect(find.text('Settings'), findsNothing);
  });

  testWidgets('the autoplay switch is off by default and turns on',
      (tester) async {
    final container = await _pumpWithContainer(tester);

    expect(find.text('Videos'), findsOneWidget);
    expect(find.text('Autoplay videos'), findsOneWidget);
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('autoplay_videos_switch')),
          )
          .value,
      isFalse,
    );

    await tester.tap(find.byKey(const ValueKey('autoplay_videos_switch')));
    await tester.pump();

    expect(container.read(appSettingsProvider).autoplayVideos, isTrue);
  });

  testWidgets('the longer-videos switch is off by default and turns on',
      (tester) async {
    final container = await _pumpWithContainer(tester);
    final switchFinder = find.byKey(const ValueKey('allow_longer_videos_switch'));

    await tester.scrollUntilVisible(
      switchFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(switchFinder);
    await tester.pump();

    expect(find.text('Allow longer videos'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(switchFinder).value, isFalse);

    await tester.tap(switchFinder);
    await tester.pump();

    final settings = container.read(appSettingsProvider);
    expect(settings.allowLongerVideos, isTrue);
    expect(settings.autoplayVideos, isFalse);
  });

  testWidgets('the longer-videos switch speaks Indonesian', (tester) async {
    await _pump(tester, locale: const Locale('id'));
    final switchFinder = find.byKey(const ValueKey('allow_longer_videos_switch'));

    await tester.scrollUntilVisible(
      switchFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(switchFinder);
    await tester.pump();

    expect(find.text('Izinkan video lebih panjang'), findsOneWidget);
    expect(find.text('Allow longer videos'), findsNothing);
  });

  testWidgets('the autoplay switch speaks Indonesian', (tester) async {
    await _pump(tester, locale: const Locale('id'));

    expect(find.text('Video'), findsOneWidget);
    expect(find.text('Putar video otomatis'), findsOneWidget);
    expect(find.text('Autoplay videos'), findsNothing);
  });
}
