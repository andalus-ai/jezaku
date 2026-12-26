import 'ar_sensor_observation.dart';
import 'models/ar_vector3.dart';

/// A rigid, rotation-only mapping between explicitly named sensor frames.
///
/// The matrix is row-major and maps a column vector from [sourceFrameId] to
/// [targetFrameId]. It must be a finite, orthonormal, right-handed rotation.
/// No platform defaults are assumed: callers must supply a mapping verified
/// for the device, sensor, and display configuration they are using.
class ARSensorCoordinateTransform {
  ARSensorCoordinateTransform({
    required this.sourceFrameId,
    required this.targetFrameId,
    required List<double> rotationRowMajor,
    this.validationTolerance = 1e-6,
  }) : rotationRowMajor = List<double>.unmodifiable(rotationRowMajor) {
    if (sourceFrameId.trim().isEmpty ||
        targetFrameId.trim().isEmpty ||
        !validationTolerance.isFinite ||
        validationTolerance <= 0 ||
        validationTolerance > 1e-3 ||
        this.rotationRowMajor.length != 9 ||
        this.rotationRowMajor.any((value) => !value.isFinite)) {
      throw ArgumentError('Invalid sensor coordinate transform metadata.');
    }
    _validateRotation();
  }

  final String sourceFrameId;
  final String targetFrameId;
  final List<double> rotationRowMajor;
  final double validationTolerance;

  void _validateRotation() {
    double at(int row, int column) => rotationRowMajor[row * 3 + column];
    for (var row = 0; row < 3; row++) {
      for (var other = 0; other < 3; other++) {
        var dot = 0.0;
        for (var column = 0; column < 3; column++) {
          dot += at(row, column) * at(other, column);
        }
        final expected = row == other ? 1.0 : 0.0;
        if ((dot - expected).abs() > validationTolerance) {
          throw ArgumentError('Sensor transform must be orthonormal.');
        }
      }
    }
    final determinant = at(0, 0) *
            (at(1, 1) * at(2, 2) - at(1, 2) * at(2, 1)) -
        at(0, 1) *
            (at(1, 0) * at(2, 2) - at(1, 2) * at(2, 0)) +
        at(0, 2) *
            (at(1, 0) * at(2, 1) - at(1, 1) * at(2, 0));
    if ((determinant - 1).abs() > validationTolerance) {
      throw ArgumentError(
        'Sensor transform must be right-handed with determinant +1.',
      );
    }
  }

  ARVector3 transformVector(ARVector3 vector) {
    if (!vector.x.isFinite || !vector.y.isFinite || !vector.z.isFinite) {
      throw ArgumentError('Sensor vectors must contain finite values.');
    }
    final m = rotationRowMajor;
    return ARVector3(
      m[0] * vector.x + m[1] * vector.y + m[2] * vector.z,
      m[3] * vector.x + m[4] * vector.y + m[5] * vector.z,
      m[6] * vector.x + m[7] * vector.y + m[8] * vector.z,
    );
  }

  /// Maps vector components while preserving all sample metadata and units.
  ARSensorObservation transformObservation(ARSensorObservation sample) {
    final vector = transformVector(ARVector3(sample.x, sample.y, sample.z));
    return ARSensorObservation(
      kind: sample.kind,
      observedAt: sample.observedAt,
      x: vector.x,
      y: vector.y,
      z: vector.z,
      unit: sample.unit,
      accuracy: sample.accuracy,
      sourceTimestampNanos: sample.sourceTimestampNanos,
      coordinateFrameId: sample.coordinateFrameId,
    );
  }

  /// Inverse of a pure rotation is its transpose.
  ARSensorCoordinateTransform get inverse => ARSensorCoordinateTransform(
        sourceFrameId: targetFrameId,
        targetFrameId: sourceFrameId,
        rotationRowMajor: <double>[
          rotationRowMajor[0], rotationRowMajor[3], rotationRowMajor[6],
          rotationRowMajor[1], rotationRowMajor[4], rotationRowMajor[7],
          rotationRowMajor[2], rotationRowMajor[5], rotationRowMajor[8],
        ],
        validationTolerance: validationTolerance,
      );

  /// Compose this source→intermediate mapping with intermediate→target.
  ARSensorCoordinateTransform then(ARSensorCoordinateTransform next) {
    if (targetFrameId != next.sourceFrameId) {
      throw ArgumentError(
        'Cannot compose sensor frames $sourceFrameId→$targetFrameId and '
        '${next.sourceFrameId}→${next.targetFrameId}.',
      );
    }
    final a = next.rotationRowMajor;
    final b = rotationRowMajor;
    final product = List<double>.filled(9, 0);
    for (var row = 0; row < 3; row++) {
      for (var column = 0; column < 3; column++) {
        for (var k = 0; k < 3; k++) {
          product[row * 3 + column] +=
              a[row * 3 + k] * b[k * 3 + column];
        }
      }
    }
    return ARSensorCoordinateTransform(
      sourceFrameId: sourceFrameId,
      targetFrameId: next.targetFrameId,
      rotationRowMajor: product,
      validationTolerance:
          validationTolerance > next.validationTolerance
              ? validationTolerance
              : next.validationTolerance,
    );
  }
}
