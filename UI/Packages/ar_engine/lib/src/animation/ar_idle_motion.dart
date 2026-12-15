import 'dart:math' as math;

import '../ar_node.dart';
import '../models/ar_quaternion.dart';
import '../models/ar_vector3.dart';
import 'ar_animation.dart';

/// The built-in kinds of idle motion for a placed 3D object.
enum ARIdleMotionKind {
  /// Slow turn around a local axis (a showroom turntable).
  spin,

  /// Gentle float upwards and back. Never goes below the placed position, so
  /// an object standing on a surface does not sink into it.
  bob,

  /// Slow grow-and-shrink, like breathing.
  breathe,
}

/// A small, declarative idle animation for a 3D object.
///
/// Idle motion works on every renderer that can move a node, so it is the
/// fallback for models that have no skeletal clips (or on renderers that
/// cannot play them). Values are clamped to a calm range: a merchant mascot
/// should look alive, not agitated.
///
/// The motion is relative to the node as placed: [build] reads the node's
/// current transform as the rest pose, so the same preset works wherever the
/// object sits.
class ARIdleMotion {
  const ARIdleMotion._(this.kind, this.periodSeconds, this.amount, this.axis);

  /// Shortest and longest allowed period, in seconds.
  static const double minPeriodSeconds = 0.5;
  static const double maxPeriodSeconds = 60;

  /// Largest bob height in metres.
  static const double maxBobMeters = 0.25;

  /// Largest breathe scale change as a fraction (0.2 = 20 %).
  static const double maxBreatheFraction = 0.2;

  /// A full turn every [periodSeconds] around [axis] (local space).
  factory ARIdleMotion.spin({
    double periodSeconds = 8,
    ARVector3 axis = ARVector3.up,
  }) {
    return ARIdleMotion._(
      ARIdleMotionKind.spin,
      _period(periodSeconds),
      0,
      axis.lengthSquared >= 1e-10 ? axis : ARVector3.up,
    );
  }

  /// Float up by [heightMeters] and back every [periodSeconds] * 2.
  factory ARIdleMotion.bob({
    double periodSeconds = 1.2,
    double heightMeters = 0.03,
  }) {
    return ARIdleMotion._(
      ARIdleMotionKind.bob,
      _period(periodSeconds),
      _clamp(heightMeters, 0, maxBobMeters),
      ARVector3.up,
    );
  }

  /// Grow by [fraction] and back every [periodSeconds] * 2.
  factory ARIdleMotion.breathe({
    double periodSeconds = 1.5,
    double fraction = 0.04,
  }) {
    return ARIdleMotion._(
      ARIdleMotionKind.breathe,
      _period(periodSeconds),
      _clamp(fraction, 0, maxBreatheFraction),
      ARVector3.up,
    );
  }

  final ARIdleMotionKind kind;

  /// Seconds for one cycle (for [ARIdleMotionKind.bob] and
  /// [ARIdleMotionKind.breathe], one way; the return trip takes as long).
  final double periodSeconds;

  /// Bob height in metres or breathe fraction. Unused by spin.
  final double amount;

  /// Spin axis in the object's local space. Unused by the other kinds.
  final ARVector3 axis;

  @override
  bool operator ==(Object other) {
    return other is ARIdleMotion &&
        other.kind == kind &&
        other.periodSeconds == periodSeconds &&
        other.amount == amount &&
        other.axis == axis;
  }

  @override
  int get hashCode => Object.hash(kind, periodSeconds, amount, axis);

  @override
  String toString() => 'ARIdleMotion(${kind.name}, ${periodSeconds}s)';

  /// The animation that plays this motion on [rest], the node as placed.
  ///
  /// The id is stable per node and kind, so starting the same motion twice
  /// replaces the first instead of stacking two.
  ARAnimation build(ARNode rest) {
    final id = '${rest.id}_idle_${kind.name}';
    switch (kind) {
      case ARIdleMotionKind.spin:
        return ARAnimation(
          id: id,
          nodeId: rest.id,
          durationSeconds: periodSeconds,
          wrapMode: ARAnimationWrapMode.loop,
          rotationTrack: ARTrack<ARQuaternion>(
            quarterTurnKeyframes(rest.rotation, axis),
            QuaternionTween(),
          ),
        );
      case ARIdleMotionKind.bob:
        return ARAnimation(
          id: id,
          nodeId: rest.id,
          durationSeconds: periodSeconds,
          wrapMode: ARAnimationWrapMode.pingPong,
          positionTrack: ARTrack<ARVector3>(
            <ARKeyframe<ARVector3>>[
              ARKeyframe<ARVector3>(0, rest.position),
              ARKeyframe<ARVector3>(
                1,
                rest.position + ARVector3.up * amount,
                curve: ARCurve.easeInOut,
              ),
            ],
            Vector3Tween(),
          ),
        );
      case ARIdleMotionKind.breathe:
        return ARAnimation(
          id: id,
          nodeId: rest.id,
          durationSeconds: periodSeconds,
          wrapMode: ARAnimationWrapMode.pingPong,
          scaleTrack: ARTrack<ARVector3>(
            <ARKeyframe<ARVector3>>[
              ARKeyframe<ARVector3>(0, rest.scale),
              ARKeyframe<ARVector3>(
                1,
                rest.scale * (1 + amount),
                curve: ARCurve.easeInOut,
              ),
            ],
            Vector3Tween(),
          ),
        );
    }
  }

  /// [current] with only the channel this motion drives put back to [rest].
  ///
  /// Anything else that changed while the motion ran, such as the owner moving
  /// the object, is kept.
  ARNode restoreRest(ARNode current, ARNode rest) {
    switch (kind) {
      case ARIdleMotionKind.spin:
        return current.copyWith(rotation: rest.rotation);
      case ARIdleMotionKind.bob:
        return current.copyWith(position: rest.position);
      case ARIdleMotionKind.breathe:
        return current.copyWith(scale: rest.scale);
    }
  }

  static double _period(double seconds) {
    return _clamp(seconds, minPeriodSeconds, maxPeriodSeconds);
  }

  static double _clamp(double value, double min, double max) {
    if (value.isNaN) return min;
    return math.min(math.max(value, min), max);
  }
}
