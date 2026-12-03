import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;
import 'package:jejaku/features/camera/widgets/camera_buttons.dart';

/// The shutter row (import, capture, anchor) and, while the cockpit is open,
/// the exposure slider and the current anchor plan above it.
class CameraBottomControls extends StatelessWidget {
  const CameraBottomControls({
    super.key,
    required this.showCockpit,
    required this.exposure,
    required this.anchorPlanLabel,
    required this.isCapturing,
    required this.isCaptured,
    required this.onExposureChanged,
    required this.onCapture,
    required this.onImport,
    required this.onAnchorSetup,
  });

  final bool showCockpit;
  final double exposure;
  final String anchorPlanLabel;

  /// A capture is being prepared: the shutter is disabled.
  final bool isCapturing;

  /// A capture was staged: the shutter shows the success state.
  final bool isCaptured;
  final ValueChanged<double> onExposureChanged;
  final VoidCallback onCapture;
  final VoidCallback onImport;
  final VoidCallback onAnchorSetup;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showCockpit) ...[
          Row(
            children: [
              const Icon(Icons.exposure, color: Colors.white70, size: 18),
              Expanded(
                child: Slider(
                  value: exposure,
                  min: -1,
                  max: 1,
                  onChanged: onExposureChanged,
                ),
              ),
              Text(
                exposure.toStringAsFixed(1),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: JzTypography.label,
                ),
              ),
            ],
          ),
          const SizedBox(height: JzSpacing.md),
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              onPressed: onAnchorSetup,
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.black.withValues(alpha: 0.24),
              ),
              icon: const Icon(Icons.view_in_ar, size: 18),
              label: Text('Anchor: $anchorPlanLabel'),
            ),
          ),
          const SizedBox(height: JzSpacing.sm),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            CameraModeButton(
              icon: Icons.photo_library_outlined,
              label: 'Import',
              onPressed: onImport,
            ),
            IconButton(
              tooltip: 'Capture memory',
              onPressed: isCapturing ? null : onCapture,
              style: IconButton.styleFrom(
                fixedSize: const Size.square(76),
                backgroundColor: isCaptured ? Colors.greenAccent : Colors.white,
                foregroundColor: Colors.black,
                shape: const CircleBorder(),
                side: const BorderSide(color: Colors.white, width: 4),
              ),
              icon: Icon(
                isCapturing
                    ? Icons.hourglass_top
                    : isCaptured
                        ? Icons.check
                        : Icons.camera_alt,
                size: 30,
              ),
            ),
            CameraModeButton(
              icon: Icons.view_in_ar,
              label: 'Anchor',
              onPressed: onAnchorSetup,
            ),
          ],
        ),
      ],
    );
  }
}
