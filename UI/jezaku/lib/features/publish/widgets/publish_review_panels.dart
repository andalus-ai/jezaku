import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';
import 'package:jejaku/features/publish/presentation/publish_presentation.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing;
import 'package:material_ui/material_ui.dart';

class PublishRecordingQualityReviewPanel extends StatelessWidget {
  const PublishRecordingQualityReviewPanel({
    required this.draft,
    required this.accepted,
    required this.onUseAnyway,
  });

  final CaptureRecordingDraft draft;
  final bool accepted;
  final VoidCallback onUseAnyway;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.errorContainer,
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
                  Icons.warning_amber,
                  color: colorScheme.onErrorContainer,
                  size: 18,
                ),
                const SizedBox(width: JzSpacing.sm),
                Expanded(
                  child: Text(
                    accepted
                        ? 'Recording quality review accepted'
                        : 'Recording quality needs review',
                    style: TextStyle(
                      color: colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${draft.recordingQualityWarningLabel}: '
              '${draft.recordingQualityDetailLabel}',
              style: TextStyle(color: colorScheme.onErrorContainer),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: accepted ? null : onUseAnyway,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Use Anyway'),
            ),
          ],
        ),
      ),
    );
  }
}

class PublishPlacementReviewPanel extends StatelessWidget {
  const PublishPlacementReviewPanel({
    required this.snapshot,
    required this.accepted,
    required this.onImproveFix,
    required this.onUseAnyway,
  });

  final CaptureSensorSnapshot snapshot;
  final bool accepted;
  final VoidCallback onImproveFix;
  final VoidCallback onUseAnyway;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final canImproveGps = canImproveGpsFix(snapshot);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.errorContainer,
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
                  Icons.warning_amber,
                  color: colorScheme.onErrorContainer,
                  size: 18,
                ),
                const SizedBox(width: JzSpacing.sm),
                Expanded(
                  child: Text(
                    accepted
                        ? 'Placement review accepted'
                        : 'Placement needs calibration',
                    style: TextStyle(
                      color: colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${snapshot.captureReadinessLabel}: '
              '${snapshot.captureGuidanceLabel}',
              style: TextStyle(color: colorScheme.onErrorContainer),
            ),
            const SizedBox(height: JzSpacing.xs),
            Text(
              'GPS ${snapshot.accuracyLabel} - '
              '${snapshot.compassStabilityLabel} - '
              '${snapshot.attitudeStabilityLabel}.',
              style: TextStyle(color: colorScheme.onErrorContainer),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: canImproveGps ? onImproveFix : null,
                  icon: const Icon(Icons.gps_fixed),
                  label: const Text('Improve GPS'),
                ),
                TextButton.icon(
                  onPressed: accepted ? null : onUseAnyway,
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Use Anyway'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
