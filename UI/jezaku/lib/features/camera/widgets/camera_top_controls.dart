import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:jejaku/features/camera/presentation/camera_presentation.dart';
import 'package:jejaku/features/camera/widgets/camera_buttons.dart';

/// Close, cockpit toggle and, while the cockpit is open, grid, level and
/// camera settings.
class CameraTopControls extends StatelessWidget {
  const CameraTopControls({
    super.key,
    required this.cockpit,
    required this.onClose,
    required this.onToggleCockpit,
    required this.onToggleGrid,
    required this.onToggleLevel,
    required this.onOpenSettings,
  });

  final CameraCockpitState cockpit;
  final VoidCallback onClose;
  final VoidCallback onToggleCockpit;
  final VoidCallback onToggleGrid;
  final VoidCallback onToggleLevel;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        RoundCameraButton(
          tooltip: 'Close',
          icon: Icons.close,
          onPressed: onClose,
        ),
        const Spacer(),
        RoundCameraButton(
          tooltip: cockpit.isVisible ? 'Hide navigation' : 'Show navigation',
          icon: cockpit.isVisible
              ? Icons.dashboard_customize
              : Icons.dashboard_customize_outlined,
          onPressed: onToggleCockpit,
        ),
        if (cockpit.isVisible) ...[
          const SizedBox(width: JzSpacing.sm),
          RoundCameraButton(
            tooltip: 'Toggle grid',
            icon: cockpit.isGridVisible ? Icons.grid_on : Icons.grid_off,
            onPressed: onToggleGrid,
          ),
          const SizedBox(width: JzSpacing.sm),
          RoundCameraButton(
            tooltip: 'Toggle level',
            icon: cockpit.isLevelVisible ? Icons.explore : Icons.explore_off,
            onPressed: onToggleLevel,
          ),
          const SizedBox(width: JzSpacing.sm),
          RoundCameraButton(
            tooltip: 'Camera settings',
            icon: Icons.tune,
            onPressed: onOpenSettings,
          ),
        ],
      ],
    );
  }
}
