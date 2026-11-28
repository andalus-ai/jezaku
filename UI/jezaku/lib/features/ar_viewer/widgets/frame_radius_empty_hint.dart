import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing;

/// Shown when there is no frame to show. With a radius it explains the
/// physical range; with a null [radiusMeters] (demo rules, no radius) it only
/// says there is nothing to show yet.
///
/// It may point toward the viewer's own nearest frame
/// ([nearestOwnFrameMeters]); it says nothing about other people's frames, so
/// it cannot be used to find them.
class FrameRadiusEmptyHint extends StatelessWidget {
  const FrameRadiusEmptyHint({
    required this.radiusMeters,
    this.nearestOwnFrameMeters,
    super.key,
  });

  final double? radiusMeters;
  final double? nearestOwnFrameMeters;

  String get message {
    final radius = radiusMeters;
    if (radius == null) {
      return 'No frames to show yet. Capture one to hang it here.';
    }
    final nearest = nearestOwnFrameMeters;
    if (nearest != null && nearest.isFinite) {
      return 'No frames within ${radius.round()} m. Your nearest frame '
          'is ${nearest.round()} m away; walk closer.';
    }
    return 'No frames within ${radius.round()} m. '
        'Walk around; frames appear as you get close.';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        key: const ValueKey('ar_no_frames_in_radius'),
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(JzRadius.md),
        child: Padding(
          padding: const EdgeInsets.all(JzSpacing.md),
          child: Row(
            children: [
              const Icon(Icons.directions_walk, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
