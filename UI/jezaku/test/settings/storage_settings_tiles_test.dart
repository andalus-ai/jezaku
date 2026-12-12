import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/services/anchor_media_repository.dart';
import 'package:jejaku/features/settings/widgets/storage_settings_tiles.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

const _healthy = AnchorMediaStorageReport(
  backendLabel: 'memory',
  cachedMediaCount: 0,
  cachedByteLength: 0,
  trackedBlobFileCount: 0,
  orphanedBlobFileCount: 0,
  hasPersistentManifest: false,
  hasBackupManifest: false,
  hasTemporaryManifest: false,
  hasInvalidManifest: false,
);

Future<void> _pump(WidgetTester tester, Widget tile, {Locale? locale}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: appSupportedLocales,
      home: Scaffold(body: tile),
    ),
  );
}

StorageSettingsTile _storage({int mb = 0, int bytes = 0}) {
  return StorageSettingsTile(
    cachedMediaMb: mb,
    cachedMediaBytes: bytes,
    storageReport: _healthy,
    onClearCache: () {},
  );
}

void main() {
  group('StorageSettingsTile', () {
    testWidgets('describes the cache in English by default', (tester) async {
      await _pump(tester, _storage());
      expect(find.text('Storage'), findsOneWidget);
      expect(find.text('Cache is empty'), findsOneWidget);

      await _pump(tester, _storage(mb: 342));
      expect(find.text('342 MB cached media'), findsOneWidget);

      await _pump(tester, _storage(bytes: 3));
      expect(find.text('3 B cached media'), findsOneWidget);

      await _pump(tester, _storage(mb: 342, bytes: 3));
      expect(find.text('342 MB + 3 B cached media'), findsOneWidget);
    });

    testWidgets('describes the cache in Indonesian', (tester) async {
      const id = Locale('id');
      await _pump(tester, _storage(), locale: id);
      await tester.pumpAndSettle();
      expect(find.text('Penyimpanan'), findsOneWidget);
      expect(find.text('Cache kosong'), findsOneWidget);
      expect(find.text('Hapus'), findsOneWidget);

      await _pump(tester, _storage(mb: 342, bytes: 3), locale: id);
      await tester.pumpAndSettle();
      expect(find.text('342 MB + 3 B media tersimpan'), findsOneWidget);
    });
  });

  testWidgets('the repair tile follows the device language', (tester) async {
    await _pump(
      tester,
      StorageRepairSettingsTile(
        report: _healthy,
        onShowDetails: () {},
        onRepair: () {},
      ),
      locale: const Locale('id'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kondisi penyimpanan media'), findsOneWidget);
    expect(find.text('Perbaiki'), findsOneWidget);
    expect(find.text('Repair'), findsNothing);
  });
}
