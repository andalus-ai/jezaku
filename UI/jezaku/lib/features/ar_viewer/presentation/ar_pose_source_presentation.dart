import 'package:jejaku/features/ar_viewer/services/ar_pose_status.dart';
import 'package:material_ui/material_ui.dart';

/// How the HUD shows where the viewer's heading comes from.
extension ARPoseSourcePresentation on ARPoseStatus {
  /// Short label for the pose-source chip.
  String get shortLabel {
    if (hasFreshPose) {
      return 'AR tracking';
    }
    if (isRelocalizing) {
      return 'Relocalizing · GPS';
    }
    return lastFrameAt == null ? 'GPS fallback' : 'AR stale · GPS';
  }

  IconData get icon {
    if (hasFreshPose) {
      return Icons.view_in_ar;
    }
    if (isRelocalizing) {
      return Icons.center_focus_weak;
    }
    return Icons.explore_outlined;
  }

  /// Primary while live, tertiary before the first frame (nothing is wrong
  /// yet) and error once the pose has gone stale or tracking was lost.
  Color color(ColorScheme colors) {
    if (hasFreshPose) {
      return colors.primary;
    }
    return lastFrameAt == null ? colors.tertiary : colors.error;
  }
}
