import 'package:flutter_test/flutter_test.dart';
import 'package:ar_engine/src/ar_sensor_observation.dart';

void main() {
  group('ARSensorObservation', () {
    test('round trips typed values and native monotonic timestamp', () {
      final original = ARSensorObservation(
        kind: ARSensorObservationKind.gyroscope,
        observedAt: DateTime.utc(2026, 12, 24, 10),
        x: 0.1,
        y: -0.2,
        z: 0.3,
        unit: ARSensorObservationUnit.radiansPerSecond,
        accuracy: ARSensorObservationAccuracy.medium,
        sourceTimestampNanos: 123456789,
      );

      final decoded = ARSensorObservation.fromMap(original.toMap());

      expect(decoded, isNotNull);
      expect(decoded!.kind, ARSensorObservationKind.gyroscope);
      expect(decoded.unit, ARSensorObservationUnit.radiansPerSecond);
      expect(decoded.accuracy, ARSensorObservationAccuracy.medium);
      expect(decoded.observedAt, original.observedAt);
      expect(decoded.sourceTimestampNanos, 123456789);
      expect(decoded.x, closeTo(0.1, 1e-9));
      expect(decoded.y, closeTo(-0.2, 1e-9));
      expect(decoded.z, closeTo(0.3, 1e-9));
    });

    test('rejects unknown kind or unit rather than guessing', () {
      expect(
        ARSensorObservation.fromMap(<String, Object?>{
          'kind': 'orientation',
          'unit': 'degrees',
          'observedAtEpochMillis': 1,
          'x': 0,
          'y': 0,
          'z': 0,
        }),
        isNull,
      );
    });

    test('rejects non-finite vector components', () {
      expect(
        ARSensorObservation.fromMap(<String, Object?>{
          'kind': 'accelerometer',
          'unit': 'metresPerSecondSquared',
          'observedAtEpochMillis': 1,
          'x': double.nan,
          'y': 0,
          'z': 0,
        }),
        isNull,
      );
    });

    test('unknown accuracy and absent monotonic time remain unknown', () {
      final sample = ARSensorObservation.fromMap(<String, Object?>{
        'kind': 'magnetometer',
        'unit': 'microtesla',
        'observedAtEpochMillis': 42,
        'x': 1,
        'y': 2,
        'z': 3,
      });

      expect(sample, isNotNull);
      expect(sample!.accuracy, ARSensorObservationAccuracy.unknown);
      expect(sample.sourceTimestampNanos, isNull);
    });
  });
}
