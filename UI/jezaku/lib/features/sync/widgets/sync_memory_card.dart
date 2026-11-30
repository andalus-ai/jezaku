import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/states/anchor_providers.dart';
import 'package:jejaku/features/home/widgets/anchor_media_detail_sheet.dart';
import 'package:jejaku/features/home/widgets/anchor_media_pill.dart';
import 'package:jejaku/features/sync/models/anchor_media_sync_manifest.dart';
import 'package:jejaku/features/sync/services/anchor_sync_coordinator.dart';
import 'package:jejaku/features/sync/services/anchor_sync_payload_builder_provider.dart';
import 'package:jejaku/features/sync/states/anchor_media_upload_queue_provider.dart';
import 'package:jejaku/features/sync/states/frame_outbox_controller.dart';
import 'package:jejaku/features/sync/widgets/frame_outbox_status_tile.dart';
import 'package:jejaku/features/sync/widgets/sync_memory_panels.dart';
import 'package:jejaku/features/sync/widgets/sync_metadata_pill.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

class SyncMemoryCard extends ConsumerWidget {
  const SyncMemoryCard({
    super.key,
    required this.memory});

  final AnchorMemory memory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final sendsForReal =
        ref.read(frameOutboxControllerProvider.notifier).isActive;
    final uploadEntries = ref.watch(anchorMediaUploadQueueProvider);
    final mediaUploadEntry = memory.mediaAttachment == null
        ? null
        : mediaUploadEntryFor(uploadEntries, memory);
    final mediaManifest = memory.mediaAttachment == null
        ? null
        : AnchorMediaSyncManifest.fromAttachment(
            memory.mediaAttachment!,
            uploadEntry: mediaUploadEntry,
          );
    final syncPayload =
        ref.watch(anchorSyncPayloadBuilderProvider).memoryPayload(memory);
    final hasPendingMetadataUpdate = _hasPendingMetadataUpdate(memory);

    return Card(
      margin: const EdgeInsets.only(bottom: JzSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_iconForSync(memory), color: colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    memory.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: JzTypography.bodyLarge,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(memory.syncStatusLabel),
                ),
              ],
            ),
            const SizedBox(height: JzSpacing.sm),
            Text(
              memory.caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
            if (hasPendingMetadataUpdate) ...[
              const SizedBox(height: 10),
              SyncMetadataUpdatePanel(
                memory: memory,
                onPreviewAr: () => Navigator.pushNamed(
                  context,
                  AppRoutes.arViewer,
                  arguments: memory.id,
                ),
                onAdjustCalibration: () => Navigator.pushNamed(
                  context,
                  AppRoutes.memoryCalibration,
                  arguments: memory.id,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                SyncMetadataPill(
                  icon: Icons.article_outlined,
                  label: syncPayload.operationLabel,
                ),
                SyncMetadataPill(
                  icon: Icons.fingerprint,
                  label: syncPayload.mutationLabel,
                ),
                SyncMetadataPill(
                  icon: memory.isPrivate
                      ? Icons.visibility_off_outlined
                      : Icons.public,
                  label: syncPayload.visibilityLabel,
                ),
                SyncMetadataPill(
                  icon: Icons.sync_alt,
                  label: memory.syncReason.label,
                ),
                if (memory.mediaAttachment != null)
                  SyncMetadataPill(
                    icon: anchorMediaIconFor(memory.mediaAttachment!.type),
                    label: anchorMediaSummaryLabel(memory.mediaAttachment!),
                  ),
                if (mediaManifest != null) ...[
                  SyncMetadataPill(
                    icon: mediaManifest.isStored
                        ? Icons.inventory_2_outlined
                        : Icons.inventory_2,
                    label: mediaManifest.statusLabel,
                  ),
                  SyncMetadataPill(
                    icon: Icons.badge_outlined,
                    label: mediaManifest.identityLabel,
                  ),
                  SyncMetadataPill(
                    icon: Icons.folder_outlined,
                    label: mediaManifest.storageLabel,
                  ),
                  SyncMetadataPill(
                    icon: Icons.data_object,
                    label: mediaManifest.payloadLabel,
                  ),
                  if (mediaManifest.modelFormatLabel != null)
                    SyncMetadataPill(
                      icon: Icons.view_in_ar_outlined,
                      label: mediaManifest.modelFormatLabel!,
                    ),
                  if (mediaManifest.modelSourceLabel != null)
                    SyncMetadataPill(
                      icon: Icons.source_outlined,
                      label: mediaManifest.modelSourceLabel!,
                    ),
                  if (mediaManifest.modelPathLabel != null)
                    SyncMetadataPill(
                      icon: Icons.category_outlined,
                      label: mediaManifest.modelPathLabel!,
                    ),
                  if (mediaManifest.modelPackageLabel != null)
                    SyncMetadataPill(
                      icon: Icons.inventory_outlined,
                      label: mediaManifest.modelPackageLabel!,
                    ),
                  if (mediaManifest.modelValidationLabel != null)
                    SyncMetadataPill(
                      icon: mediaManifest.modelValidationIsValid == false
                          ? Icons.error_outline
                          : Icons.verified_outlined,
                      label: mediaManifest.modelValidationLabel!,
                    ),
                  for (final issueLabel
                      in mediaManifest.modelValidationIssueLabels)
                    SyncMetadataPill(
                      icon: mediaManifest.modelValidationErrorLabels
                              .contains(issueLabel)
                          ? Icons.error_outline
                          : Icons.tips_and_updates_outlined,
                      label: issueLabel,
                    ),
                  if (mediaManifest.modelRenderProfileLabel != null)
                    SyncMetadataPill(
                      icon: mediaManifest.modelRequiresPreparation
                          ? Icons.build_circle_outlined
                          : mediaManifest.modelUsesAnyPrimitiveFallback
                              ? Icons.category_outlined
                              : Icons.view_in_ar_outlined,
                      label: mediaManifest.modelRenderProfileLabel!,
                    ),
                  for (final profileLabel
                      in mediaManifest.modelRenderProfileLabels)
                    SyncMetadataPill(
                      icon: Icons.devices_outlined,
                      label: profileLabel,
                    ),
                  for (final noteLabel in mediaManifest.modelRenderProfileNotes)
                    SyncMetadataPill(
                      icon: Icons.tips_and_updates_outlined,
                      label: noteLabel,
                    ),
                  if (mediaManifest.requiresUpload) ...[
                    SyncMetadataPill(
                      icon: _mediaUploadIcon(mediaManifest.uploadStatus),
                      label: mediaManifest.uploadStatusLabel,
                    ),
                    SyncMetadataPill(
                      icon: Icons.refresh,
                      label: mediaManifest.retryLabel,
                    ),
                  ] else
                    const SyncMetadataPill(
                      icon: Icons.check_circle_outline,
                      label: 'No media upload needed',
                    ),
                  if (mediaManifest.requiresUpload &&
                      mediaManifest.errorMessage != null)
                    SyncMetadataPill(
                      icon: Icons.error_outline,
                      label: mediaManifest.errorMessage!,
                    ),
                ],
                SyncMetadataPill(
                  icon: Icons.schedule,
                  label: memory.capturedTimelineLabel,
                ),
                SyncMetadataPill(
                  icon: Icons.gps_fixed,
                  label:
                      '+/- ${memory.captureMetadata.gpsAccuracyMeters.toStringAsFixed(1)} m',
                ),
                SyncMetadataPill(
                  icon: Icons.navigation,
                  label: memory.captureMetadata.headingLabel,
                ),
                SyncMetadataPill(
                  icon: _cloudAnchorIcon(memory.captureMetadata),
                  label: memory.captureMetadata.cloudAnchorStatusLabel(),
                ),
              ],
            ),
            if (memory.mediaAttachment?.recordingMetadataLabels.isNotEmpty ==
                true) ...[
              const SizedBox(height: JzSpacing.md),
              SyncRecordingProfilePanel(
                attachment: memory.mediaAttachment!,
              ),
            ],
            if (memory.mediaAttachment?.needsRecordingQualityReview ==
                true) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  key: ValueKey('sync_quality_review_accept_${memory.id}'),
                  onPressed: () => _acceptRecordingQualityReview(context, ref),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Accept Quality Review'),
                ),
              ),
            ],
            FrameOutboxStatusTile(memoryId: memory.id),
            const SizedBox(height: JzSpacing.md),
            if (mediaManifest != null) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: ValueKey('sync_media_inspect_${memory.id}'),
                      onPressed: () => showAnchorMediaDetailSheet(
                        context,
                        memory: memory,
                      ),
                      icon: const Icon(Icons.info_outline),
                      label: const Text('Inspect Media'),
                    ),
                  ),
                  if (mediaManifest.requiresUpload) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: ValueKey('sync_media_upload_${memory.id}'),
                        onPressed: mediaManifest.uploadStatus ==
                                    AnchorMediaUploadStatus.uploading ||
                                mediaManifest.uploadStatus ==
                                    AnchorMediaUploadStatus.uploaded
                            ? null
                            : () => _uploadMedia(
                                  context,
                                  ref,
                                ),
                        icon: Icon(
                          _mediaUploadButtonIcon(mediaManifest.uploadStatus),
                        ),
                        label: Text(_mediaUploadButtonLabel(mediaManifest)),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: JzSpacing.md),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pushNamed(
                      context,
                      AppRoutes.memoryDetails,
                      arguments: memory.id,
                    ),
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Details'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _markSynced(
                      context,
                      ref,
                      hasMedia: mediaManifest != null,
                    ),
                    icon: Icon(
                      sendsForReal && !_hasPendingMetadataUpdate(memory)
                          ? Icons.cloud_upload_outlined
                          : _markSyncedButtonIcon(memory),
                    ),
                    label: Text(
                      _markSyncedButtonLabel(
                        memory,
                        sendsForReal: sendsForReal,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _uploadMedia(
    BuildContext context,
    WidgetRef ref,
  ) {
    _showOutcome(
      context,
      ref.read(anchorSyncCoordinatorProvider).uploadMedia(memory),
    );
  }

  void _markSynced(
    BuildContext context,
    WidgetRef ref, {
    required bool hasMedia,
  }) {
    _showOutcome(
      context,
      ref.read(anchorSyncCoordinatorProvider).markMemorySynced(
            memory,
            includeMedia: hasMedia,
          ),
    );
  }

  void _acceptRecordingQualityReview(BuildContext context, WidgetRef ref) {
    final didUpdate = ref
        .read(nearbyAnchorsProvider.notifier)
        .markRecordingQualityReviewed(memory.id);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            didUpdate
                ? 'Recording quality review accepted.'
                : 'Recording quality review is already current.',
          ),
        ),
      );
  }

  void _showOutcome(BuildContext context, AnchorSyncOutcome outcome) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(outcome.message)),
      );
  }

  IconData _iconForSync(AnchorMemory memory) {
    if (memory.syncReason.isUpdate &&
        memory.syncStatus != AnchorSyncStatus.synced) {
      return Icons.edit_note;
    }

    return switch (memory.syncStatus) {
      AnchorSyncStatus.queued => Icons.cloud_upload_outlined,
      AnchorSyncStatus.uploading => Icons.sync,
      AnchorSyncStatus.synced => Icons.cloud_done,
      AnchorSyncStatus.failed => Icons.error_outline,
    };
  }

  bool _hasPendingMetadataUpdate(AnchorMemory memory) {
    return memory.syncReason.isUpdate &&
        memory.syncStatus != AnchorSyncStatus.synced;
  }

  IconData _markSyncedButtonIcon(AnchorMemory memory) {
    if (_hasPendingMetadataUpdate(memory)) {
      return Icons.edit_note;
    }
    return Icons.cloud_done;
  }

  String _markSyncedButtonLabel(
    AnchorMemory memory, {
    required bool sendsForReal,
  }) {
    if (_hasPendingMetadataUpdate(memory)) {
      return 'Mark Metadata Synced';
    }
    if (memory.syncReason == AnchorSyncReason.newCapture) {
      // With a server behind the app the button really sends the frame.
      return sendsForReal ? 'Send Now' : 'Mark Upload Synced';
    }
    return 'Mark Synced';
  }

  IconData _cloudAnchorIcon(AnchorCaptureMetadata metadata) {
    if (!metadata.hasCloudAnchor) {
      return Icons.cloud_off;
    }
    if (metadata.isCloudAnchorExpired()) {
      return Icons.warning_amber;
    }
    return Icons.cloud_done;
  }

  IconData _mediaUploadIcon(AnchorMediaUploadStatus status) {
    return switch (status) {
      AnchorMediaUploadStatus.queued => Icons.cloud_queue,
      AnchorMediaUploadStatus.uploading => Icons.sync,
      AnchorMediaUploadStatus.uploaded => Icons.cloud_done,
      AnchorMediaUploadStatus.failed => Icons.error_outline,
    };
  }

  IconData _mediaUploadButtonIcon(AnchorMediaUploadStatus status) {
    return switch (status) {
      AnchorMediaUploadStatus.failed => Icons.refresh,
      AnchorMediaUploadStatus.uploaded => Icons.cloud_done,
      AnchorMediaUploadStatus.queued ||
      AnchorMediaUploadStatus.uploading =>
        Icons.cloud_upload_outlined,
    };
  }

  String _mediaUploadButtonLabel(AnchorMediaSyncManifest manifest) {
    return switch (manifest.uploadStatus) {
      AnchorMediaUploadStatus.failed => 'Retry Media',
      AnchorMediaUploadStatus.uploaded => 'Media Uploaded',
      AnchorMediaUploadStatus.uploading => 'Uploading Media',
      AnchorMediaUploadStatus.queued => 'Upload Media',
    };
  }
}
