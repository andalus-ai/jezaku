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
    );
  }
}
