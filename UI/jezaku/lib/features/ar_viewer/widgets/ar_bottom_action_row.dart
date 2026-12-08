import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

/// The viewer's two main actions: browse the frames as a list, or photograph
/// through the running AR session. Capture is disabled while a capture is
/// already in progress.
class ARBottomActionRow extends StatelessWidget {
  const ARBottomActionRow({
    super.key,
    required this.isCaptureBusy,
    required this.onList,
    required this.onCapture,
  });

  final bool isCaptureBusy;
  final VoidCallback onList;
  final VoidCallback onCapture;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onList,
            icon: const Icon(Icons.list),
            label: const Text('List'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white38),
            ),
          ),
        ),
        const SizedBox(width: JzSpacing.md),
        Expanded(
          child: FilledButton.icon(
            key: const ValueKey('ar_viewer_capture_button'),
            // Photograph through the running AR session. The separate camera
            // screen competes with ARCore for the camera, which leaves AR
            // stale and saves a generated placeholder.
            onPressed: isCaptureBusy ? null : onCapture,
            icon: const Icon(Icons.add_a_photo),
            label: const Text('Capture'),
          ),
        ),
      ],
    );
  }
}
