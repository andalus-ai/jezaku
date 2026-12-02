import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/calibration/services/calibration_corrections.dart';
import 'package:jejaku/features/calibration/widgets/calibration_snackbars.dart';
import 'package:jejaku/features/calibration/widgets/calibration_review_panels.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/states/anchor_providers.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

class CalibrationReviewCard extends ConsumerWidget {
  const CalibrationReviewCard({required this.memory});

  final AnchorMemory memory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metadata = memory.captureMetadata;
    final colorScheme = Theme.of(context).colorScheme;
    final suggestion = metadata.suggestedCorrection;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.tune, color: colorScheme.primary),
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
                  avatar: const Icon(Icons.warning_amber, size: 18),
                  label: Text(metadata.calibrationIssueCountLabel),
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
            const SizedBox(height: JzSpacing.md),
            CalibrationReasonPanel(metadata: metadata),
            const SizedBox(height: JzSpacing.md),
            SuggestedCorrectionPanel(suggestion: suggestion),
            const SizedBox(height: JzSpacing.md),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                CalibrationReviewMetric(
                  icon: Icons.gps_fixed,
                  label: metadata.accuracyLabel,
                ),
                CalibrationReviewMetric(
                  icon: Icons.navigation,
                  label: metadata.headingLabel,
                ),
                CalibrationReviewMetric(
                  icon: Icons.screen_rotation_alt,
                  label: metadata.attitudeLabel,
                ),
                CalibrationReviewMetric(
                  icon: Icons.schedule,
                  label: memory.capturedTimelineLabel,
                ),
                CalibrationReviewMetric(
                  icon: Icons.place_outlined,
                  label: memory.locationLabel,
                ),
              ],
            ),
            const SizedBox(height: JzSpacing.md),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.memoryDetails,
                    arguments: memory.id,
                  ),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Details'),
                ),
                OutlinedButton.icon(
                  key: ValueKey('calibration_review_preview_ar_${memory.id}'),
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.arViewer,
                    arguments: memory.id,
                  ),
                  icon: const Icon(Icons.view_in_ar),
                  label: const Text('Preview AR'),
                ),
                OutlinedButton.icon(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.memoryCalibration,
                    arguments: memory.id,
                  ),
                  icon: const Icon(Icons.tune),
                  label: const Text('Calibrate'),
                ),
                FilledButton.icon(
                  key: ValueKey(
                    'calibration_review_apply_suggestion_${memory.id}',
                  ),
                  onPressed: () => _applySuggestedCorrection(
                    context,
                    ref,
                    memory,
                  ),
                  icon: const Icon(Icons.auto_fix_high),
                  label: const Text('Apply suggestion'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _applySuggestedCorrection(
    BuildContext context,
    WidgetRef ref,
    AnchorMemory memory,
  ) {
    final messenger = ScaffoldMessenger.of(context);
    final undo = applySuggestedCorrections(
      ref.read(nearbyAnchorsProvider.notifier),
      [memory],
    );

    showCalibrationUndoSnackBar(
      messenger: messenger,
      message: 'Suggested correction applied to ${memory.title}.',
      restoredMessage: 'Correction restored for ${memory.title}.',
      onUndo: undo,
    );
  }
}
