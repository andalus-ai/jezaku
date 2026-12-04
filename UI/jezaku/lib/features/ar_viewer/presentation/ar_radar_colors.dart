import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:material_ui/material_ui.dart';

/// Colour of a frame's dot on the AR radar.
///
/// Order matters: the focused frame always stands out, then frames that need
/// calibration, then private ones, then frames in view; anything else is
/// dimmed.
Color radarDotColor(ARMemoryProjection anchor, bool isFocused) {
  if (isFocused) {
    return Colors.cyanAccent.shade100;
  }
  if (anchor.memory.needsCalibrationReview) {
    return Colors.redAccent.shade100;
  }
  if (anchor.memory.isPrivate) {
    return Colors.amberAccent;
  }
  if (anchor.projection.isVisible) {
    return Colors.lightBlueAccent;
  }
  return Colors.white54;
}
