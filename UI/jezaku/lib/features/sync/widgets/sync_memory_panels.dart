import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/sync/widgets/sync_metadata_pill.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing;
import 'package:material_ui/material_ui.dart';

class SyncMetadataUpdatePanel extends StatelessWidget {
  const SyncMetadataUpdatePanel({
    super.key,
    required this.memory,
    required this.onPreviewAr,
    required this.onAdjustCalibration,
  });

  final AnchorMemory memory;
  final VoidCallback onPreviewAr;
  final VoidCallback onAdjustCalibration;

  @override
  Widget build(BuildContext context) {
    final metadata = memory.captureMetadata;
    final colorScheme = Theme.of(context).colorScheme;
    final hasCorrection = metadata.hasManualCorrection;

    return DecoratedBox(
      key: ValueKey('sync_metadata_update_panel_${memory.id}'),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(JzRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  hasCorrection ? Icons.tune : Icons.edit_note,
                  color: colorScheme.onSecondaryContainer,
                  size: 18,
                ),
                const SizedBox(width: JzSpacing.sm),
                Expanded(
                  child: Text(
                    hasCorrection
                        ? 'Calibration metadata pending'
                        : 'Metadata update pending',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onSecondaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: JzSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SyncMetadataPill(
                  icon: Icons.view_in_ar,
                  label: metadata.anchorType,
                ),
                if (hasCorrection) ...[
                  SyncMetadataPill(
                    icon: Icons.open_with,
                    label: metadata.manualCorrectionOffsetLabel,
                  ),
                  SyncMetadataPill(
                    icon: Icons.schedule,
                    label: metadata.manualCorrectionSavedLabel,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: ValueKey('sync_metadata_preview_ar_${memory.id}'),
                    onPressed: onPreviewAr,
                    icon: const Icon(Icons.view_in_ar),
                    label: const Text('Preview AR'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    key: ValueKey(
                      'sync_metadata_adjust_calibration_${memory.id}',
                    ),
                    onPressed: onAdjustCalibration,
                    icon: const Icon(Icons.tune),
                    label: const Text('Adjust'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SyncRecordingProfilePanel extends StatelessWidget {
  const SyncRecordingProfilePanel({
    super.key,
    required this.attachment});

  final AnchorMediaAttachment attachment;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.18)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.video_settings_outlined,
                  color: colorScheme.onPrimaryContainer,
                  size: 18,
                ),
                const SizedBox(width: JzSpacing.sm),
                Expanded(
                  child: Text(
                    'AR recording profile',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            if (attachment.recordingQualityWarningLabel != null) ...[
              const SizedBox(height: JzSpacing.sm),
              SyncRecordingQualityNotice(attachment: attachment),
            ],
            const SizedBox(height: JzSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final label in attachment.recordingMetadataLabels)
                  SyncMetadataPill(
                    icon: recordingProfileIcon(label),
                    label: label,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SyncRecordingQualityNotice extends StatelessWidget {
  const SyncRecordingQualityNotice({
    super.key,
    required this.attachment});

  final AnchorMediaAttachment attachment;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(JzRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: JzSpacing.sm),
        child: Row(
          children: [
            Icon(
              Icons.warning_amber,
              size: 16,
              color: colorScheme.onErrorContainer,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${attachment.recordingQualityWarningLabel} - '
                '${attachment.recordingQualityDetailLabel}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

IconData recordingProfileIcon(String label) {
  final normalized = label.toLowerCase();
  if (normalized.contains('fps')) {
    return Icons.speed;
  }
  if (normalized.contains('mbps') || normalized == 'mp4') {
    return Icons.movie_creation_outlined;
  }
  if (normalized.contains('overlay') || normalized.contains('raw ar')) {
    return Icons.view_in_ar;
  }
  if (normalized.contains('audio') || normalized == 'silent') {
    return Icons.mic_none;
  }
  return Icons.data_object_outlined;
}
