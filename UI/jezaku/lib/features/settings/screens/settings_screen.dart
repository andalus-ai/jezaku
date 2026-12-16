import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/ar_viewer/models/ar_scene_diagnostics_export_bundle_cache.dart';
import 'package:jejaku/features/ar_viewer/services/ar_model_asset_cache_provider.dart';
import 'package:jejaku/features/ar_viewer/services/ar_scene_diagnostics_export_bundle_store.dart';
import 'package:jejaku/features/auth/widgets/account_settings_tile.dart';
import 'package:jejaku/features/camera/services/ar_capture_diagnostics_cache_store.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';
import 'package:jejaku/features/frame_styles/widgets/frame_look_preview.dart';
import 'package:jejaku/features/frame_styles/widgets/frame_style_sheet.dart';
import 'package:jejaku/features/home/services/anchor_media_maintenance_service.dart';
import 'package:jejaku/features/home/services/anchor_media_repository.dart';
import 'package:jejaku/features/home/states/anchor_providers.dart';
import 'package:jejaku/features/settings/presentation/privacy_safety_summary.dart';
import 'package:jejaku/features/settings/presentation/storage_labels.dart';
import 'package:jejaku/features/settings/screens/privacy_safety_screen.dart';
import 'package:jejaku/features/settings/states/settings_providers.dart';
import 'package:jejaku/features/settings/widgets/ar_diagnostics_cache_widgets.dart';
import 'package:jejaku/features/settings/widgets/ar_model_cache_settings_tile.dart';
import 'package:jejaku/features/settings/widgets/ar_scene_diagnostics_bundle_cache_widgets.dart';
import 'package:jejaku/features/settings/widgets/media_storage_diagnostics_sheet.dart';
import 'package:jejaku/features/settings/widgets/settings_section_header.dart';
import 'package:jejaku/features/settings/widgets/storage_settings_tiles.dart';
import 'package:jejaku/features/sync/services/anchor_media_upload_queue_maintenance_service.dart';
import 'package:jejaku/features/sync/states/anchor_media_upload_queue_provider.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(appSettingsProvider);
    final controller = ref.read(appSettingsProvider.notifier);
    ref.watch(anchorMediaRepositoryRevisionProvider);
    final anchors = ref.watch(nearbyAnchorsProvider);
    final mediaRepository = ref.watch(anchorMediaRepositoryProvider);
    final arDiagnosticsCache = ref.watch(arCaptureDiagnosticsCacheProvider);
    final arDiagnosticsBundleCache =
        ref.watch(arSceneDiagnosticsExportBundleCacheProvider);
    final modelCacheStats = ref.watch(arModelAssetCacheStatsProvider);
    final modelCacheEntries = ref.watch(arModelAssetCacheEntriesProvider);
    final modelCacheIntegrity = ref.watch(arModelAssetCacheIntegrityProvider);
    final modelCacheBytes = modelCacheStats.when<int>(
      data: (stats) => stats.byteLength,
      error: (error, stackTrace) => 0,
      loading: () => 0,
    );
    final storageReport = mediaRepository.inspectStorage();
    final cachedMediaBytes = mediaRepository.cachedByteLength + modelCacheBytes;
    final mediaMaintenancePlan = ref
        .watch(anchorMediaMaintenanceServiceProvider)
        .plan(memories: anchors, repository: mediaRepository);
    final mediaUploadQueueMaintenancePlan =
        ref.watch(anchorMediaUploadQueueMaintenanceServiceProvider).plan(
              memories: anchors,
              uploadEntries: ref.watch(anchorMediaUploadQueueProvider),
            );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: JzSpacing.xl),
        children: [
          SettingsSectionHeader(title: l10n.settingsSectionNotifications),
          SwitchListTile(
            key: const ValueKey('nearby_notifications_switch'),
            secondary: const Icon(Icons.notifications_outlined),
            title: Text(l10n.settingsNearbyTitle),
            subtitle: Text(l10n.settingsNearbySubtitle),
            value: settings.nearbyNotifications,
            onChanged: controller.setNearbyNotifications,
          ),
          const Divider(),
          SettingsSectionHeader(title: l10n.settingsSectionPrivacyAnchoring),
          SwitchListTile(
            key: const ValueKey('private_default_switch'),
            secondary: const Icon(Icons.lock_outline),
            title: Text(l10n.settingsPrivateDefaultTitle),
            subtitle: Text(l10n.settingsPrivateDefaultSubtitle),
            value: settings.privateByDefault,
            onChanged: controller.setPrivateByDefault,
          ),
          SwitchListTile(
            key: const ValueKey('high_accuracy_switch'),
            secondary: const Icon(Icons.gps_fixed),
            title: Text(l10n.settingsHighAccuracyTitle),
            subtitle: Text(l10n.settingsHighAccuracySubtitle),
            value: settings.highAccuracyMode,
            onChanged: controller.setHighAccuracyMode,
          ),
          const Divider(),
          SettingsSectionHeader(title: l10n.settingsSectionVideos),
          SwitchListTile(
            key: const ValueKey('autoplay_videos_switch'),
            secondary: const Icon(Icons.play_circle_outline),
            title: Text(l10n.settingsAutoplayTitle),
            subtitle: Text(l10n.settingsAutoplaySubtitle),
            value: settings.autoplayVideos,
            onChanged: controller.setAutoplayVideos,
          ),
          SwitchListTile(
            key: const ValueKey('allow_longer_videos_switch'),
            secondary: const Icon(Icons.timer_outlined),
            title: Text(l10n.settingsLongerVideosTitle),
            subtitle: Text(l10n.settingsLongerVideosSubtitle),
            value: settings.allowLongerVideos,
            onChanged: controller.setAllowLongerVideos,
          ),
          const Divider(),
          SettingsSectionHeader(title: l10n.settingsSectionFamilySafety),
          SwitchListTile(
            key: const ValueKey('family_location_alerts_switch'),
            secondary: const Icon(Icons.location_searching_outlined),
            title: Text(l10n.settingsFamilyAlertsTitle),
            subtitle: Text(l10n.settingsFamilyAlertsSubtitle),
            value: settings.familyLocationAlerts,
            onChanged: controller.setFamilyLocationAlerts,
          ),
          SwitchListTile(
            key: const ValueKey('guardian_digest_switch'),
            secondary: const Icon(Icons.summarize_outlined),
            title: Text(l10n.settingsGuardianDigestTitle),
            subtitle: Text(l10n.settingsGuardianDigestSubtitle),
            value: settings.weeklyGuardianDigest,
            onChanged: controller.setWeeklyGuardianDigest,
          ),
          SwitchListTile(
            key: const ValueKey('approval_reminders_switch'),
            secondary: const Icon(Icons.fact_check_outlined),
            title: Text(l10n.settingsApprovalRemindersTitle),
            subtitle: Text(l10n.settingsApprovalRemindersSubtitle),
            value: settings.approvalReminders,
            onChanged: controller.setApprovalReminders,
          ),
          const Divider(),
          StorageSettingsTile(
            cachedMediaMb: settings.cachedMediaMb,
            cachedMediaBytes: cachedMediaBytes,
            storageReport: storageReport,
            onClearCache: () => _confirmClearCache(
              context,
              controller.clearCachedMedia,
            ),
          ),
          ARModelCacheSettingsTile(
            stats: modelCacheStats,
            entries: modelCacheEntries,
            integrity: modelCacheIntegrity,
            onRepairIntegrity: () => ref
                .read(arModelAssetCacheMaintenanceProvider)
                .repairIntegrity(),
            onRepairManifests: () => ref
                .read(arModelAssetCacheMaintenanceProvider)
                .repairManifests(),
          ),
          ARDiagnosticsCacheSettingsTile(
            cache: arDiagnosticsCache,
            onShowDetails: () => _showARDiagnosticsCache(
              context,
              ref,
              arDiagnosticsCache,
            ),
            onClearCache: arDiagnosticsCache.isEmpty
                ? null
                : () => _clearARDiagnosticsCache(context, ref),
          ),
          if (storageReport.hasStorageWarnings)
            StorageRepairSettingsTile(
              report: storageReport,
              onShowDetails: () => _showMediaStorageDiagnostics(
                context,
                storageReport,
              ),
              onRepair: () => _repairMediaStorage(context, ref),
            ),
          if (mediaMaintenancePlan.hasOrphanedMedia)
            UnusedMediaSettingsTile(
              plan: mediaMaintenancePlan,
              onCleanUnused: () => _cleanUnusedMedia(context, ref),
            ),
          if (mediaUploadQueueMaintenancePlan.hasStaleEntries)
            StaleUploadSettingsTile(
              plan: mediaUploadQueueMaintenancePlan,
              onCleanStale: () => _cleanStaleMediaUploads(context, ref),
            ),
          ARSceneDiagnosticsBundleCacheSettingsTile(
            cache: arDiagnosticsBundleCache,
            onShowDetails: () => _showARSceneDiagnosticsBundleCache(
              context,
              ref,
              arDiagnosticsBundleCache,
            ),
            onClearCache: arDiagnosticsBundleCache.isEmpty
                ? null
                : () => _clearARSceneDiagnosticsBundleCache(context, ref),
          ),
          const AccountSettingsTile(),
          ListTile(
            key: const ValueKey('default_frame_tile'),
            leading: const Icon(Icons.filter_frames_outlined),
            title: Text(l10n.settingsDefaultFrameTitle),
            subtitle: Text(
              l10n.settingsDefaultFrameSubtitle(
                frameLookLabel(settings.defaultFrameLookId),
              ),
            ),
            trailing: FrameLookPreview(
              lookId: settings.defaultFrameLookId,
              colorValue: settings.defaultFrameColorValue,
              size: 28,
            ),
            onTap: () => changeDefaultFrameStyle(context, ref),
          ),
          ListTile(
            key: const ValueKey('privacy_safety_tile'),
            leading: const Icon(Icons.security_outlined),
            title: Text(l10n.settingsPrivacySafetyTitle),
            subtitle: Text(privacySafetySummaryText(l10n, settings)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PrivacySafetyScreen(),
                ),
              );
            },
          ),
          const Divider(),
          SettingsSectionHeader(title: l10n.settingsSectionAbout),
          ListTile(
            key: const ValueKey('legal_tile'),
            leading: const Icon(Icons.gavel_outlined),
            title: Text(l10n.settingsLegalTitle),
            subtitle: Text(l10n.settingsLegalSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.legal),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClearCache(
    BuildContext context,
    VoidCallback clearCachedMedia,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(dialogContext.l10n.settingsClearCacheTitle),
          content: Text(dialogContext.l10n.settingsClearCacheBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.l10n.settingsCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(dialogContext.l10n.settingsClear),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    clearCachedMedia();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(context.l10n.settingsCacheCleared)),
      );
  }

  void _cleanUnusedMedia(BuildContext context, WidgetRef ref) {
    final result =
        ref.read(anchorMediaMaintenanceServiceProvider).purgeUnreferencedMedia(
              memories: ref.read(nearbyAnchorsProvider),
              repository: ref.read(anchorMediaRepositoryProvider),
            );
    if (!context.mounted) {
      return;
    }

    final l10n = context.l10n;
    final message = result.removedAny
        ? l10n.settingsUnusedMediaCleaned
        : l10n.settingsNoUnusedMedia;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _repairMediaStorage(BuildContext context, WidgetRef ref) {
    final result = ref.read(anchorMediaRepositoryProvider).repairStorage();
    if (!context.mounted) {
      return;
    }

    final l10n = context.l10n;
    final summary = storageRepairSummaryText(l10n, result);
    final message =
        result.repairedAny ? l10n.settingsStorageRepaired(summary) : summary;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showMediaStorageDiagnostics(
    BuildContext context,
    AnchorMediaStorageReport report,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return MediaStorageDiagnosticsSheet(report: report);
      },
    );
  }

  void _showARDiagnosticsCache(
    BuildContext context,
    WidgetRef ref,
    ARCaptureDiagnosticsMemoryCache cache,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return ARDiagnosticsCacheSheet(
          cache: cache,
          onClearCache: cache.isEmpty
              ? null
              : () {
                  _clearARDiagnosticsCache(context, ref);
                  Navigator.of(sheetContext).pop();
                },
        );
      },
    );
  }

  void _clearARDiagnosticsCache(BuildContext context, WidgetRef ref) {
    ref.read(captureSessionProvider.notifier).clearArDiagnosticsCache();
    ref.invalidate(arCaptureDiagnosticsCacheProvider);
    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(context.l10n.settingsArDiagnosticsCleared)),
      );
  }

  void _showARSceneDiagnosticsBundleCache(
    BuildContext context,
    WidgetRef ref,
    ARSceneDiagnosticsExportBundleCache cache,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return ARSceneDiagnosticsBundleCacheSheet(
          cache: cache,
          onClearCache: cache.isEmpty
              ? null
              : () {
                  _clearARSceneDiagnosticsBundleCache(context, ref);
                  Navigator.of(sheetContext).pop();
                },
        );
      },
    );
  }

  void _clearARSceneDiagnosticsBundleCache(
    BuildContext context,
    WidgetRef ref,
  ) {
    ref.read(arSceneDiagnosticsExportBundleCacheStoreProvider).clearCache();
    ref.invalidate(arSceneDiagnosticsExportBundleCacheProvider);
    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(context.l10n.settingsArBundlesCleared)),
      );
  }

  void _cleanStaleMediaUploads(BuildContext context, WidgetRef ref) {
    final removedCount = ref
        .read(anchorMediaUploadQueueProvider.notifier)
        .purgeStaleMedia(ref.read(nearbyAnchorsProvider));
    if (!context.mounted) {
      return;
    }

    final l10n = context.l10n;
    final message = removedCount == 0
        ? l10n.settingsNoStaleUploads
        : l10n.settingsStaleUploadsCleaned;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
