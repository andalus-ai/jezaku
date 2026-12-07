import 'dart:math' as math;

import 'package:jejaku/features/ar_viewer/presentation/ar_radar_geometry.dart';
import 'package:jejaku/features/home/models/anchor_journey_step.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

/// Arrow and words telling the viewer which way to turn for the next stop.
class ARNextStopDirectionCue extends StatelessWidget {
  const ARNextStopDirectionCue({
    super.key,
    required this.step,
    required this.headingDegrees,
  });

  final AnchorJourneyStep step;
  final double headingDegrees;

  @override
  Widget build(BuildContext context) {
    final bearingDegrees = step.nextLegBearingDegrees;
    final directionLabel = step.nextLegDirectionLabel;
    if (bearingDegrees == null || directionLabel == null) {
      return const SizedBox.shrink();
    }

    final relativeDegrees = relativeBearingDegrees(
      bearingDegrees,
      headingDegrees,
    );

    return DecoratedBox(
      key: const ValueKey('ar_journey_direction_cue'),
      decoration: BoxDecoration(
        color: Colors.cyanAccent.shade100.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(
          color: Colors.cyanAccent.shade100.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: JzSpacing.sm,
          vertical: 6,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.rotate(
              angle: relativeDegrees * math.pi / 180,
              child: Icon(
                Icons.navigation,
                color: Colors.cyanAccent.shade100,
                size: 17,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '${turnLabel(relativeDegrees)} toward $directionLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.cyanAccent.shade100,
                  fontSize: JzTypography.label,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
