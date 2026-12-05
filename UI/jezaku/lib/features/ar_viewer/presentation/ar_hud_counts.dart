import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';

/// The figures on the HUD pills: how many frames are in view, how many are
/// reliably placed and how many need a calibration review.
///
/// During a wall trail only the trail's stops count, so the HUD describes the
/// trail rather than every frame nearby.
class ARHudCounts {
  const ARHudCounts({
    required this.isWallTrail,
    required this.total,
    required this.visible,
    required this.reliable,
    required this.review,
  });

  factory ARHudCounts.of({
    required List<ARMemoryProjection> anchors,
    required int totalAnchors,
    required Map<String, int> trailStopNumbers,
  }) {
    final isWallTrail = trailStopNumbers.isNotEmpty;
    final counted = isWallTrail
        ? anchors
            .where((anchor) => trailStopNumbers.containsKey(anchor.memory.id))
            .toList()
        : anchors;
    return ARHudCounts(
      isWallTrail: isWallTrail,
      total: isWallTrail ? counted.length : totalAnchors,
      visible: counted.where((anchor) => anchor.projection.isVisible).length,
      reliable: counted
          .where((anchor) => anchor.projection.assessment.isReliable)
          .length,
      review:
          counted.where((anchor) => anchor.memory.needsCalibrationReview).length,
    );
  }

  final bool isWallTrail;
  final int total;
  final int visible;
  final int reliable;
  final int review;

  String get inViewLabel => isWallTrail
      ? '$visible/$total trail in view'
      : '$visible/$total in view';

  String get reliableLabel => '$reliable reliable';

  String get reviewLabel => '$review review';
}
