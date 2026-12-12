import 'package:jejaku/features/home/services/anchor_media_maintenance_service.dart';
import 'package:jejaku/features/home/services/anchor_media_repository.dart';
import 'package:jejaku/features/settings/presentation/storage_labels.dart';
import 'package:jejaku/features/settings/services/settings_diagnostics_formatters.dart';
import 'package:jejaku/features/sync/services/anchor_media_upload_queue_maintenance_service.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

class StorageSettingsTile extends StatelessWidget {
  const StorageSettingsTile({
    required this.cachedMediaMb,
    required this.cachedMediaBytes,
    required this.storageReport,
    required this.onClearCache,
    super.key,
  });

  final int cachedMediaMb;
  final int cachedMediaBytes;
  final AnchorMediaStorageReport storageReport;
  final VoidCallback onClearCache;

  @override
  Widget build(BuildContext context) {
    final hasCache = cachedMediaMb > 0 || cachedMediaBytes > 0;
    final l10n = context.l10n;

    return ListTile(
      leading: const Icon(Icons.storage_outlined),
      title: Text(l10n.settingsStorageTitle),
      subtitle: Text(_storageLabel(l10n)),
      trailing: TextButton.icon(
        key: const ValueKey('clear_cached_media_button'),
        onPressed: hasCache ? onClearCache : null,
        icon: const Icon(Icons.delete_outline),
        label: Text(l10n.settingsClear),
      ),
    );
  }

  String _storageLabel(AppLocalizations l10n) {
    final cacheLabel = _cacheLabel(l10n);
    if (!storageReport.hasStorageWarnings) {
      return cacheLabel;
    }
    return '$cacheLabel - ${storageStatusText(l10n, storageReport)}';
  }

  String _cacheLabel(AppLocalizations l10n) {
    if (cachedMediaMb <= 0 && cachedMediaBytes <= 0) {
      return l10n.settingsCacheEmpty;
    }
    if (cachedMediaMb > 0 && cachedMediaBytes > 0) {
      return l10n.settingsCacheMbAndBytes(
        cachedMediaMb,
        formatCacheBytes(cachedMediaBytes),
      );
    }
    if (cachedMediaMb > 0) {
      return l10n.settingsCacheMb(cachedMediaMb);
    }
    return l10n.settingsCacheBytes(formatCacheBytes(cachedMediaBytes));
  }
}

class StorageRepairSettingsTile extends StatelessWidget {
  const StorageRepairSettingsTile({
    required this.report,
    required this.onShowDetails,
    required this.onRepair,
    super.key,
  });

  final AnchorMediaStorageReport report;
  final VoidCallback onShowDetails;
  final VoidCallback onRepair;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: const ValueKey('repair_media_storage_tile'),
      leading: const Icon(Icons.healing_outlined),
      title: Text(context.l10n.settingsStorageHealthTitle),
      subtitle: Text(storageStatusText(context.l10n, report)),
      onTap: onShowDetails,
      trailing: TextButton.icon(
        key: const ValueKey('repair_media_storage_button'),
        onPressed: onRepair,
        icon: const Icon(Icons.build_outlined),
        label: Text(context.l10n.settingsRepair),
      ),
    );
  }
}

class UnusedMediaSettingsTile extends StatelessWidget {
  const UnusedMediaSettingsTile({
    required this.plan,
    required this.onCleanUnused,
    super.key,
  });

  final AnchorMediaMaintenancePlan plan;
  final VoidCallback onCleanUnused;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: const ValueKey('unused_media_cache_tile'),
      leading: const Icon(Icons.delete_sweep_outlined),
      title: Text(context.l10n.settingsUnusedMediaTitle),
      subtitle: Text(
        '${unusedMediaText(context.l10n, plan)} - '
        '${formatCacheBytes(plan.orphanedByteLength)}',
      ),
      trailing: TextButton.icon(
        key: const ValueKey('clean_unused_media_button'),
        onPressed: onCleanUnused,
        icon: const Icon(Icons.cleaning_services_outlined),
        label: Text(context.l10n.settingsClean),
      ),
    );
  }
}

class StaleUploadSettingsTile extends StatelessWidget {
  const StaleUploadSettingsTile({
    required this.plan,
    required this.onCleanStale,
    super.key,
  });

  final AnchorMediaUploadQueueMaintenancePlan plan;
  final VoidCallback onCleanStale;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: const ValueKey('stale_media_upload_tile'),
      leading: const Icon(Icons.sync_problem_outlined),
      title: Text(context.l10n.settingsStaleUploadsTitle),
      subtitle: Text(staleUploadsText(context.l10n, plan)),
      trailing: TextButton.icon(
        key: const ValueKey('clean_stale_media_uploads_button'),
        onPressed: onCleanStale,
        icon: const Icon(Icons.playlist_remove_outlined),
        label: Text(context.l10n.settingsClean),
      ),
    );
  }
}

