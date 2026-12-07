import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_placement_quality_color.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:material_ui/material_ui.dart';

/// Outline colour of a floating frame: red when it needs a calibration review,
/// otherwise the colour of its placement quality.
Color anchorBubbleQualityColor(ARMemoryProjection anchor) {
  return anchor.memory.needsCalibrationReview
      ? Colors.redAccent.shade100
      : arPlacementQualityColor(anchor.projection.quality);
}

/// Whether the floating card with the media preview is drawn, or only the
/// status chip.
bool anchorShowsMediaPlane(AnchorMemory memory, List<String> wallTitles) {
  return memory.mediaAttachment != null || wallTitles.isNotEmpty;
}

/// Caption under the media preview.
String anchorMediaCaption(
  AnchorMediaAttachment? attachment,
  List<String> wallTitles,
) {
  return attachment?.type.label ??
      (wallTitles.isNotEmpty ? 'Virtual wall' : 'AR memory');
}

/// What a screen reader announces for a floating frame.
String anchorBubbleSemanticLabel(
  ARMemoryProjection anchor, {
  required bool isFocused,
  required int? stopNumber,
}) {
  final memory = anchor.memory;
  final projection = anchor.projection;
  return <String?>[
    memory.title,
    stopNumber == null ? null : 'Trail stop $stopNumber',
    isFocused ? 'Currently focused' : 'Not focused',
    projection.isVisible ? 'Visible in camera view' : 'Outside camera view',
    '${projection.distanceLabel}, ${projection.directionLabel}',
    'Anchor health: ${memory.anchorHealthLabel}',
    if (memory.needsCalibrationReview) 'Needs calibration review',
    if (memory.isPrivate) 'Private anchor',
  ].whereType<String>().join('. ');
}

/// Leading icon of the status chip: focus, then calibration warning, then
/// in view; frames out of view point the way to turn.
IconData anchorStatusIcon(
  ARMemoryProjection anchor, {
  required bool isFocused,
}) {
  if (isFocused) {
    return Icons.center_focus_strong;
  }
  if (anchor.memory.needsCalibrationReview) {
    return Icons.warning_amber;
  }
  if (anchor.projection.isVisible) {
    return Icons.photo;
  }
  return anchor.projection.relativeHeadingDegrees > 0
      ? Icons.keyboard_arrow_right
      : Icons.keyboard_arrow_left;
}

/// The chip's second line: distance, direction and anchor health.
String anchorStatusLine(ARMemoryProjection anchor) {
  return '${anchor.projection.distanceLabel} • '
      '${anchor.projection.directionLabel} • '
      '${anchor.memory.anchorHealthLabel}';
}
