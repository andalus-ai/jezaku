import 'ar_display_orientation.dart';

/// Live, timestamped observation from a physical device motion sensor.
enum ARSensorObservationKind { accelerometer, gyroscope, magnetometer }

/// Sensor-reported quality where the platform exposes a meaningful value.
enum ARSensorObservationAccuracy { unreliable, low, medium, high, unknown }

/// Unit carried by a sensor observation; values are never silently converted.
enum ARSensorObservationUnit { metresPerSecondSquared, radiansPerSecond, microtesla }

/// One ephemeral sensor sample. The engine does not persist or buffer history.
class ARSensorObservation {
  const ARSensorObservation({
    required this.kind,
    required this.observedAt,
    required this.x,
    required this.y,
    required this.z,
    required this.unit,
    this.accuracy = ARSensorObservationAccuracy.unknown,
    this.sourceTimestampNanos,
    this.coordinateFrameId,
    this.displayOrientation,
  });

  final ARSensorObservationKind kind;
  final DateTime observedAt;
  final double x;
  final double y;
  final double z;
  final ARSensorObservationUnit unit;
  final ARSensorObservationAccuracy accuracy;

  /// Native monotonic timestamp, when supplied. It is not a wall-clock value.
  final int? sourceTimestampNanos;

  /// Opaque, provider-scoped frame identity supplied by the native adapter.
  ///
  /// This identifies the coordinate frame in which [x], [y], and [z] were
  /// reported. It does not describe axis direction, handedness, display
  /// rotation, or camera alignment. Values from different providers must not
  /// be treated as equivalent without an explicit verified transform.
  final String? coordinateFrameId;

  /// Display-orientation metadata sampled alongside this sensor callback.
  /// It never changes the native sensor vector or its coordinate frame.
  final ARDisplayOrientationObservation? displayOrientation;

  bool get hasFiniteValues => x.isFinite && y.isFinite && z.isFinite;

  Map<String, Object?> toMap() => <String, Object?>{
        'kind': kind.name,
        'observedAtEpochMillis': observedAt.toUtc().millisecondsSinceEpoch,
        'x': x,
        'y': y,
        'z': z,
        'unit': unit.name,
        'accuracy': accuracy.name,
        if (sourceTimestampNanos != null)
          'sourceTimestampNanos': sourceTimestampNanos,
        if (coordinateFrameId != null) 'coordinateFrameId': coordinateFrameId,
        if (displayOrientation != null)
          'displayOrientation': displayOrientation!.toMap(),
      };

  static ARSensorObservation? fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return null;
    final kind = ARSensorObservationKind.values.where(
      (value) => value.name == map['kind'],
    );
    final unit = ARSensorObservationUnit.values.where(
      (value) => value.name == map['unit'],
    );
    final timestamp = map['observedAtEpochMillis'];
    final x = map['x'];
    final y = map['y'];
    final z = map['z'];
    if (kind.isEmpty ||
        unit.isEmpty ||
        timestamp is! num ||
        x is! num ||
        y is! num ||
        z is! num) {
      return null;
    }
    final values = <double>[x.toDouble(), y.toDouble(), z.toDouble()];
    if (values.any((value) => !value.isFinite)) return null;
    final accuracy = ARSensorObservationAccuracy.values.firstWhere(
      (value) => value.name == map['accuracy'],
      orElse: () => ARSensorObservationAccuracy.unknown,
    );
    final rawNativeTime = map['sourceTimestampNanos'];
    final rawFrameId = map['coordinateFrameId'];
    final frameId = rawFrameId is String && rawFrameId.trim().isNotEmpty
        ? rawFrameId
        : null;
    return ARSensorObservation(
      kind: kind.first,
      observedAt: DateTime.fromMillisecondsSinceEpoch(
        timestamp.toInt(),
        isUtc: true,
      ),
      x: values[0],
      y: values[1],
      z: values[2],
      unit: unit.first,
      accuracy: accuracy,
      sourceTimestampNanos:
          rawNativeTime is num ? rawNativeTime.toInt() : null,
      coordinateFrameId: frameId,
      displayOrientation: map['displayOrientation'] is Map
          ? ARDisplayOrientationObservation.fromMap(
              map['displayOrientation'] as Map<dynamic, dynamic>,
            )
          : null,
    );
  }
}
