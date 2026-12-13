import 'package:ar_engine/ar_engine.dart' show ARGestureType;
import 'package:jejaku/features/ar_objects/models/spatial_object_type.dart';

/// Turns a raw gesture into what the person means.
///
/// A tap activates, a long press asks for details, a double tap selects, and
/// drag, fling, pinch and twist all mean "transform" (which the dispatcher
/// only honours for the owner while editing).
SpatialIntent spatialIntentFromGesture(ARGestureType gesture) {
  return switch (gesture) {
    ARGestureType.tap => SpatialIntent.activate,
    ARGestureType.longPress => SpatialIntent.openDetails,
    ARGestureType.doubleTap => SpatialIntent.select,
    ARGestureType.drag ||
    ARGestureType.fling ||
    ARGestureType.scale ||
    ARGestureType.rotate =>
      SpatialIntent.transform,
  };
}
