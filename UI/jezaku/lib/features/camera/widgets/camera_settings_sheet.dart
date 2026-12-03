import 'package:material_ui/material_ui.dart';
import 'package:jejaku/features/camera/presentation/camera_presentation.dart';

/// Switches for the cockpit, grid and level assist. Each switch closes the
/// sheet and reports the new state through [onChanged].
Future<void> showCameraSettingsSheet(
  BuildContext context, {
  required CameraCockpitState current,
  required ValueChanged<CameraCockpitState> onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      void apply(CameraCockpitState next) {
        Navigator.pop(sheetContext);
        onChanged(next);
      }

      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SwitchListTile(
              title: const Text('Cockpit navigation'),
              value: current.isVisible,
              onChanged: (value) => apply(current.copyWith(isVisible: value)),
            ),
            SwitchListTile(
              title: const Text('Grid'),
              value: current.isGridVisible,
              onChanged: (value) =>
                  apply(current.copyWith(isGridVisible: value)),
            ),
            SwitchListTile(
              title: const Text('Level assist'),
              value: current.isLevelVisible,
              onChanged: (value) =>
                  apply(current.copyWith(isLevelVisible: value)),
            ),
          ],
        ),
      );
    },
  );
}
