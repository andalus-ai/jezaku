import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/services/anchor_media_maintenance_service.dart';
import 'package:jejaku/features/home/services/anchor_media_repository.dart';
import 'package:jejaku/features/settings/presentation/storage_labels.dart';
import 'package:jejaku/features/sync/services/anchor_media_upload_queue_maintenance_service.dart';
import 'package:jejaku/l10n/app_localizations_en.dart';
import 'package:jejaku/l10n/app_localizations_id.dart';

AnchorMediaStorageReport _report({
  int orphans = 0,
  bool temporary = false,
  bool backup = false,
  bool invalid = false,
}) {
  return AnchorMediaStorageReport(
    backendLabel: 'memory',
    cachedMediaCount: 0,
    cachedByteLength: 0,
    trackedBlobFileCount: 0,
    orphanedBlobFileCount: orphans,
    hasPersistentManifest: true,
    hasBackupManifest: backup,
    hasTemporaryManifest: temporary,
    hasInvalidManifest: invalid,
  );
}

AnchorMediaStorageRepairResult _repair({
  int orphans = 0,
  bool temporary = false,
  bool backup = false,
  bool invalid = false,
  bool restored = false,
  bool rebuilt = false,
}) {
  return AnchorMediaStorageRepairResult(
    removedOrphanedBlobFileCount: orphans,
    removedTemporaryManifest: temporary,
    removedBackupManifest: backup,
    removedInvalidManifest: invalid,
    restoredBackupManifest: restored,
    rebuiltManifest: rebuilt,
  );
}

void main() {
  final en = AppLocalizationsEn();
  final id = AppLocalizationsId();

  group('English matches the labels the services export', () {
    final reports = [
      _report(),
      _report(orphans: 1),
      _report(orphans: 4, temporary: true),
      _report(orphans: 1, temporary: true, backup: true, invalid: true),
      _report(backup: true),
    ];
    for (var i = 0; i < reports.length; i++) {
      test('storage status #$i', () {
        expect(storageStatusText(en, reports[i]), reports[i].statusLabel);
      });
    }

    final repairs = [
      _repair(),
      _repair(orphans: 1, temporary: true, backup: true, invalid: true),
      _repair(orphans: 3, restored: true),
      _repair(rebuilt: true),
    ];
    for (var i = 0; i < repairs.length; i++) {
      test('repair summary #$i', () {
        expect(storageRepairSummaryText(en, repairs[i]), repairs[i].summaryLabel);
      });
    }
  });

  group('Indonesian', () {
    test('storage status', () {
      expect(storageStatusText(id, _report()), 'Penyimpanan sehat');
      expect(
        storageStatusText(id, _report(orphans: 2, temporary: true)),
        '2 berkas media yatim, manifes sementara menunggu',
      );
    });

    test('repair summary', () {
      expect(
        storageRepairSummaryText(id, _repair()),
        'Penyimpanan media sudah sehat.',
      );
      expect(
        storageRepairSummaryText(id, _repair(orphans: 1, rebuilt: true)),
        '1 berkas media yatim dihapus, manifes dibangun ulang',
      );
    });
  });

  test('unused media and stale uploads are counted with plurals', () {
    const none = AnchorMediaMaintenancePlan(
      referencedMediaIds: <String>{},
      orphanedMedia: [],
    );
    expect(unusedMediaText(en, none), '0 unused media items');
    expect(unusedMediaText(id, none), '0 media tidak terpakai');

    const noStale = AnchorMediaUploadQueueMaintenancePlan(
      validUploadKeys: <String>{},
      staleEntries: [],
    );
    expect(staleUploadsText(en, noStale), '0 stale media uploads');
    expect(staleUploadsText(id, noStale), '0 unggahan media usang');
  });
}
