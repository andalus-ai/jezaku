import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing;
import 'package:material_ui/material_ui.dart';

class PlacementConfidencePanel extends StatelessWidget {
  const PlacementConfidencePanel({required this.snapshot});

  final CaptureSensorSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(JzRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Placement Confidence',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Chip(
                  key: const ValueKey('placement_confidence_chip'),
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.insights_outlined, size: 16),
                  label: Text(snapshot.placementConfidencePercentLabel),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              snapshot.placementConfidenceLabel,
              style: TextStyle(
                color: colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: JzSpacing.sm),
            ConfidenceFactorRow(
              icon: Icons.gps_fixed,
              label: 'GPS',
              value: '${snapshot.qualityLabel} ${snapshot.accuracyLabel}',
            ),
            ConfidenceFactorRow(
              icon: Icons.navigation,
              label: 'Heading',
              value: snapshot.compassLabel,
            ),
            ConfidenceFactorRow(
              icon: Icons.screen_rotation_alt,
              label: 'Level',
              value: '${snapshot.attitudeStabilityLabel} '
                  '${snapshot.attitudeLabel}',
            ),
          ],
        ),
      ),
    );
  }
}

class ConfidenceFactorRow extends StatelessWidget {
  const ConfidenceFactorRow({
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
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: colorScheme.primary),
          const SizedBox(width: JzSpacing.sm),
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
