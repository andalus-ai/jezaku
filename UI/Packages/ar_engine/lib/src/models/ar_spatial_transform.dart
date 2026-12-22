import 'ar_pose.dart';
import 'ar_quaternion.dart';
import 'ar_vector3.dart';

/// Stable identifier for a spatial coordinate frame.
///
/// Names are scoped by the producer (for example, `ar-session:abc`,
/// `anchor:123`, or `object:frame-7`). They are not interchangeable merely
/// because their labels look similar.
class ARCoordinateFrame {
  ARCoordinateFrame(String value) : value = _validate(value);

  final String value;

  static String _validate(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(value, 'value', 'Frame ID must not be empty.');
    }
    return normalized;
  }

  Map<String, dynamic> toMap() => {'value': value};

  factory ARCoordinateFrame.fromMap(Map<dynamic, dynamic> map) =>
      ARCoordinateFrame(map['value'] as String);

  @override
  String toString() => value;

  @override
  bool operator ==(Object other) =>
      other is ARCoordinateFrame && value == other.value;

  @override
  int get hashCode => value.hashCode;
}

/// A rigid transform mapping coordinates expressed in [sourceFrame] into
/// [destinationFrame].
///
/// [pose] is the source frame's pose expressed in destination-frame
/// coordinates. Translation uses metres. Rotation uses a unit quaternion.
/// The transform is timestamped so callers can reject stale frame relations.
///
/// Composition follows frame direction: A->B followed by B->C yields A->C.
class ARSpatialTransform {
  ARSpatialTransform({
    required this.sourceFrame,
    required this.destinationFrame,
    required this.pose,
    required DateTime observedAt,
  }) : observedAt = observedAt.toUtc() {
    if (sourceFrame == destinationFrame) {
      // Identity transforms are valid, but callers should construct them
      // explicitly with identity pose to avoid ambiguous frame semantics.
      if (!_isIdentityPose(pose)) {
        throw ArgumentError(
          'A transform from a frame to itself must be identity.',
        );
      }
    }
    _validatePose(pose);
  }

  final ARCoordinateFrame sourceFrame;
  final ARCoordinateFrame destinationFrame;
  final ARPose pose;
  final DateTime observedAt;

  /// Maps a point in this transform's source frame into its destination.
  ARVector3 transformPoint(ARVector3 point) {
    _validateVector(point, 'point');
    return pose.rotation.normalized.rotateVector(point) + pose.position;
  }

  /// Maps a direction, excluding translation.
  ARVector3 transformDirection(ARVector3 direction) {
    _validateVector(direction, 'direction');
    return pose.rotation.normalized.rotateVector(direction);
  }

  /// Inverts the frame mapping: B->A for an A->B transform.
  ARSpatialTransform get inverse => ARSpatialTransform(
        sourceFrame: destinationFrame,
        destinationFrame: sourceFrame,
        pose: pose.inverse,
        observedAt: observedAt,
      );

  /// Compose this A->B transform with [next] B->C to produce A->C.
  ///
  /// Throws when frame IDs do not match. The resulting observation time is
  /// the older of the two inputs because the composed relation is only as
  /// current as its stalest constituent.
  ARSpatialTransform then(ARSpatialTransform next) {
    if (destinationFrame != next.sourceFrame) {
      throw ArgumentError(
        'Cannot compose $sourceFrame->$destinationFrame with '
        '${next.sourceFrame}->${next.destinationFrame}: frame mismatch.',
      );
    }
    final timestamp = observedAt.isBefore(next.observedAt)
        ? observedAt
        : next.observedAt;
    return ARSpatialTransform(
      sourceFrame: sourceFrame,
      destinationFrame: next.destinationFrame,
      pose: pose.transformedBy(next.pose),
      observedAt: timestamp,
    );
  }

  Map<String, dynamic> toMap() => {
        'sourceFrame': sourceFrame.toMap(),
        'destinationFrame': destinationFrame.toMap(),
        'pose': pose.toMap(),
        'observedAt': observedAt.toIso8601String(),
        'translationUnit': 'meter',
        'rotationRepresentation': 'quaternion_xyzw',
      };

  factory ARSpatialTransform.fromMap(Map<dynamic, dynamic> map) {
    if (map['translationUnit'] != 'meter' ||
        map['rotationRepresentation'] != 'quaternion_xyzw') {
      throw const FormatException(
        'Unsupported spatial transform units or rotation representation.',
      );
    }
    return ARSpatialTransform(
      sourceFrame:
          ARCoordinateFrame.fromMap(map['sourceFrame'] as Map<dynamic, dynamic>),
      destinationFrame: ARCoordinateFrame.fromMap(
        map['destinationFrame'] as Map<dynamic, dynamic>,
      ),
      pose: ARPose.fromMap(map['pose'] as Map<dynamic, dynamic>),
      observedAt: DateTime.parse(map['observedAt'] as String),
    );
  }

  static void _validatePose(ARPose pose) {
    _validateVector(pose.position, 'pose.position');
    final q = pose.rotation;
    final values = [q.x, q.y, q.z, q.w];
    if (values.any((value) => !value.isFinite) ||
        q.lengthSquared < 1e-20) {
      throw ArgumentError('Pose rotation must be finite and non-zero.');
    }
  }

  static void _validateVector(ARVector3 vector, String name) {
    if (![vector.x, vector.y, vector.z].every((value) => value.isFinite)) {
      throw ArgumentError('$name must contain only finite coordinates.');
    }
  }

  static bool _isIdentityPose(ARPose pose) {
    final p = pose.position;
    final q = pose.rotation.normalized;
    return p.x.abs() < 1e-9 &&
        p.y.abs() < 1e-9 &&
        p.z.abs() < 1e-9 &&
        q.x.abs() < 1e-9 &&
        q.y.abs() < 1e-9 &&
        q.z.abs() < 1e-9 &&
        (q.w.abs() - 1).abs() < 1e-9;
  }
}
