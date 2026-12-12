import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/states/sample_data_provider.dart';
import 'package:jejaku/features/settings/screens/settings_screen.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, {Locale? locale}) async {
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
}
