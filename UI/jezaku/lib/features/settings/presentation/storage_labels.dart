import 'package:jejaku/features/home/services/anchor_media_maintenance_service.dart';
import 'package:jejaku/features/home/services/anchor_media_repository.dart';
import 'package:jejaku/features/sync/services/anchor_media_upload_queue_maintenance_service.dart';
import 'package:jejaku/l10n/l10n.dart';

// Device-language versions of the labels the media services expose in English.
// The English getters on the services stay: they are written into exported
// diagnostics bundles, which are read by people debugging a report, not shown
// in the UI.

/// "Storage healthy", or the issues joined with commas.
String storageStatusText(AppLocalizations l10n, AnchorMediaStorageReport r) {
  if (!r.hasStorageWarnings) {
    return l10n.storageHealthy;
  }
  return [
    if (r.orphanedBlobFileCount > 0)
      l10n.storageIssueOrphanedFiles(r.orphanedBlobFileCount),
    if (r.hasTemporaryManifest) l10n.storageIssueTemporaryManifest,
    if (r.hasBackupManifest) l10n.storageIssueBackupManifest,
    if (r.hasInvalidManifest) l10n.storageIssueRecoveryManifest,
  ].join(', ');
}

/// What a storage repair did, or that nothing needed repairing.
String storageRepairSummaryText(
  AppLocalizations l10n,
  AnchorMediaStorageRepairResult r,
) {
  if (!r.repairedAny) {
    return l10n.storageAlreadyHealthy;
  }
  return [
    if (r.removedOrphanedBlobFileCount > 0)
      l10n.storageActionRemovedOrphanedFiles(r.removedOrphanedBlobFileCount),
    if (r.removedTemporaryManifest) l10n.storageActionClearedTemporaryManifest,
    if (r.removedBackupManifest) l10n.storageActionClearedBackupManifest,
    if (r.removedInvalidManifest) l10n.storageActionClearedRecoveryManifest,
    if (r.restoredBackupManifest) l10n.storageActionRestoredBackupManifest,
    if (r.rebuiltManifest) l10n.storageActionRebuiltManifest,
  ].join(', ');
}

String unusedMediaText(AppLocalizations l10n, AnchorMediaMaintenancePlan p) =>
    l10n.unusedMediaCount(p.orphanedMediaCount);

String staleUploadsText(
  AppLocalizations l10n,
  AnchorMediaUploadQueueMaintenancePlan p,
) =>
    l10n.staleUploadsCount(p.staleEntryCount);
