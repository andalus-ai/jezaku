import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing;
import 'package:material_ui/material_ui.dart';

class MemoryPrecisionCard extends StatelessWidget {
  const MemoryPrecisionCard({required this.memory});

  final AnchorMemory memory;

  @override
  Widget build(BuildContext context) {
    final metadata = memory.captureMetadata;
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Anchor Precision',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(memory.anchorHealthLabel),
                ),
              ],
            ),
            if (memory.needsCalibrationReview) ...[
              const SizedBox(height: JzSpacing.md),
              MemoryPrecisionReviewBanner(metadata: metadata),
            ],
            const SizedBox(height: JzSpacing.md),
            MemoryPrecisionRow(
              icon: Icons.gps_fixed,
              label: 'GPS accuracy',
              value: metadata.accuracyLabel,
            ),
            MemoryPrecisionRow(
              icon: Icons.height,
              label: 'Altitude',
              value: '${metadata.altitudeMeters.toStringAsFixed(1)} m',
            ),
            MemoryPrecisionRow(
              icon: Icons.navigation,
              label: 'Heading',
              value: metadata.headingLabel,
            ),
            MemoryPrecisionRow(
              icon: Icons.screen_rotation_alt,
              label: 'Pitch / Roll',
              value: metadata.attitudeLabel,
            ),
            MemoryPrecisionRow(
              icon:
                  metadata.hasCloudAnchor ? Icons.cloud_done : Icons.cloud_off,
              label: 'Cloud anchor',
              value: metadata.cloudAnchorStatusLabel(),
            ),
            const Divider(height: 24),
            Row(
              children: [
                Icon(Icons.hub_outlined, size: 18, color: colorScheme.primary),
                const SizedBox(width: JzSpacing.sm),
                Expanded(child: Text(metadata.anchorType)),
              ],
            ),
            const SizedBox(height: JzSpacing.sm),
            Row(
              children: [
                Icon(
                  Icons.sensors_outlined,
                  size: 18,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: JzSpacing.sm),
                Expanded(child: Text(metadata.captureSource)),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                Icon(Icons.open_with, size: 18, color: colorScheme.primary),
                const SizedBox(width: JzSpacing.sm),
                Expanded(
                  child: Text(metadata.manualCorrectionOffsetLabel),
                ),
              ],
            ),
            if (metadata.hasManualCorrection) ...[
              const SizedBox(height: JzSpacing.sm),
              Row(
                children: [
                  Icon(Icons.history, size: 18, color: colorScheme.primary),
                  const SizedBox(width: JzSpacing.sm),
                  Expanded(child: Text(metadata.manualCorrectionSavedLabel)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class MemoryPrecisionReviewBanner extends StatelessWidget {
  const MemoryPrecisionReviewBanner({required this.metadata});

  final AnchorCaptureMetadata metadata;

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
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.warning_amber,
              size: 18,
              color: colorScheme.onErrorContainer,
            ),
            const SizedBox(width: JzSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Placement needs calibration',
                    style: TextStyle(
                      color: colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: JzSpacing.xs),
                  Text(
                    '${metadata.calibrationReasonLabel}. '
                    '${metadata.calibrationGuidanceLabel}',
                    style: TextStyle(color: colorScheme.onErrorContainer),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MemoryPrecisionRow extends StatelessWidget {
  const MemoryPrecisionRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: JzSpacing.sm),
      child: Row(
        children: [
          Icon(icon, size: 18, color: colorScheme.primary),
          const SizedBox(width: JzSpacing.sm),
          Expanded(child: Text(label)),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
