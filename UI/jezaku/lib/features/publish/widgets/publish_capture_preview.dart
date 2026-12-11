import 'package:jejaku/features/camera/states/capture_session_provider.dart';
import 'package:jejaku/features/publish/presentation/publish_presentation.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing;
import 'package:material_ui/material_ui.dart';

class PublishCapturePreview extends StatelessWidget {
  const PublishCapturePreview({
    required this.captureSession,
    required this.recordingQualityReviewAccepted,
  });

  final CaptureSessionState captureSession;
  final bool recordingQualityReviewAccepted;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bytes = captureSession.capturedBytes;
    final recordingDraft = captureSession.recordingDraft;

    return AspectRatio(
      aspectRatio: 4 / 3,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(JzRadius.md),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
          ),
          child: recordingDraft != null
              ? PublishRecordingPreview(
                  draft: recordingDraft,
                  qualityReviewAccepted: recordingQualityReviewAccepted,
                )
              : bytes == null
                  ? const Center(child: Icon(Icons.photo_camera, size: 64))
                  : Image.memory(
                      bytes,
                      key: const ValueKey('publish_capture_preview_image'),
                      semanticLabel: 'Captured photo preview',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Center(
                          child: Icon(Icons.broken_image_outlined, size: 64),
                        );
                      },
                    ),
        ),
      ),
    );
  }
}

class PublishRecordingPreview extends StatelessWidget {
  const PublishRecordingPreview({
    required this.draft,
    required this.qualityReviewAccepted,
  });

  final CaptureRecordingDraft draft;
  final bool qualityReviewAccepted;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      key: const ValueKey('publish_recording_preview'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.video_file_outlined,
              size: 64,
              color: colorScheme.primary,
            ),
            const SizedBox(height: 10),
            Text(
              draft.label,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              draft.detailLabel,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            PublishRecordingHealthSummary(
              draft: draft,
              qualityReviewAccepted: qualityReviewAccepted,
            ),
            if (draft.recordingQualityWarningLabel != null) ...[
              const SizedBox(height: 10),
              PublishRecordingQualityNotice(draft: draft),
            ],
            if (draft.metadataLabels.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final label in draft.metadataLabels)
                    PublishRecordingMetadataChip(label: label),
                ],
              ),
            ],
            const SizedBox(height: JzSpacing.xs),
            Text(
              draft.filePath,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class PublishRecordingHealthSummary extends StatelessWidget {
  const PublishRecordingHealthSummary({
    required this.draft,
    required this.qualityReviewAccepted,
  });

  final CaptureRecordingDraft draft;
  final bool qualityReviewAccepted;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final needsReview = recordingNeedsQualityReview(
      draft,
      qualityReviewAccepted: qualityReviewAccepted,
    );
    final label = recordingHealthLabel(
      draft,
      qualityReviewAccepted: qualityReviewAccepted,
    );
    final backgroundColor =
        needsReview ? colorScheme.errorContainer : colorScheme.primaryContainer;
    final foregroundColor = needsReview
        ? colorScheme.onErrorContainer
        : colorScheme.onPrimaryContainer;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(JzRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: JzSpacing.sm),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              needsReview
                  ? Icons.warning_amber_rounded
                  : Icons.verified_outlined,
              color: foregroundColor,
              size: 16,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '$label - ${draft.recordingHealthDetailLabel}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: foregroundColor,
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

class PublishRecordingQualityNotice extends StatelessWidget {
  const PublishRecordingQualityNotice({required this.draft});

  final CaptureRecordingDraft draft;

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
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.warning_amber,
              size: 16,
              color: colorScheme.onErrorContainer,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '${draft.recordingQualityWarningLabel} - '
                '${draft.recordingQualityDetailLabel}',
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

class PublishRecordingMetadataChip extends StatelessWidget {
  const PublishRecordingMetadataChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.18)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: JzSpacing.sm, vertical: JzSpacing.xs),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}
