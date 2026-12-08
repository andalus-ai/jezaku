import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:jejaku/features/ar_viewer/presentation/ar_pose_source_presentation.dart';
import 'package:jejaku/features/ar_viewer/services/ar_pose_status.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_hud_controls.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_placement_quality_chip.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:material_ui/material_ui.dart';

/// Placement-quality and pose-source chips on one wrapping row.
///
/// Rebuilds when the placement assessment changes and reads the pose status
/// fresh each time, so the pose chip's label, colour and tooltip always match
/// the current tracking state. The pose chip's tooltip carries the full
/// explanation, so the short label never has to be the only cue.
class ARStatusChips extends StatelessWidget {
  const ARStatusChips({
    super.key,
    required this.assessment,
    required this.poseStatus,
  });

  final ValueListenable<JejakuGeospatialAssessment> assessment;
  final ARPoseStatus Function() poseStatus;

  static const placementChipKey = ValueKey('ar_placement_quality_chip');
  static const poseChipKey = ValueKey('ar_pose_source_status');

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<JejakuGeospatialAssessment>(
      valueListenable: assessment,
      builder: (context, assessment, _) {
        final pose = poseStatus();
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ARPlacementQualityChip(
              key: placementChipKey,
              assessment: assessment,
            ),
            HudPill(
              key: poseChipKey,
              icon: pose.icon,
              label: pose.shortLabel,
              color: pose.color(Theme.of(context).colorScheme),
              tooltip: pose.sourceDetail,
            ),
          ],
        );
      },
    );
  }
}
