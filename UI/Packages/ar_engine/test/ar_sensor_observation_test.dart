import 'package:flutter_test/flutter_test.dart';
import 'package:ar_engine/src/ar_sensor_observation.dart';

void main() {
  group('ARSensorObservation', () {
    test('round trips typed values, timestamps and coordinate frame identity', () {
      final original = ARSensorObservation(
        kind: ARSensorObservationKind.gyroscope,
        observedAt: DateTime.utc(2026, 12, 24, 10),
        x: 0.1,
        y: -0.2,
        z: 0.3,
        unit: ARSensorObservationUnit.radiansPerSecond,
        accuracy: ARSensorObservationAccuracy.medium,
        sourceTimestampNanos: 123456789,
        coordinateFrameId: 'android.sensor-event.device',
      );

      final decoded = ARSensorObservation.fromMap(original.toMap());

      expect(decoded, isNotNull);
      expect(decoded!.kind, ARSensorObservationKind.gyroscope);
      expect(decoded.unit, ARSensorObservationUnit.radiansPerSecond);
      expect(decoded.accuracy, ARSensorObservationAccuracy.medium);
      expect(decoded.observedAt, original.observedAt);
      expect(decoded.sourceTimestampNanos, 123456789);
      expect(decoded.coordinateFrameId, 'android.sensor-event.device');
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

    test('missing or invalid frame identity remains unknown', () {
      final missing = ARSensorObservation.fromMap(<String, Object?>{
        'kind': 'magnetometer',
        'unit': 'microtesla',
        'observedAtEpochMillis': 42,
        'x': 1,
        'y': 2,
        'z': 3,
      });
      final blank = ARSensorObservation.fromMap(<String, Object?>{
        'kind': 'magnetometer',
        'unit': 'microtesla',
        'observedAtEpochMillis': 42,
        'x': 1,
        'y': 2,
        'z': 3,
        'coordinateFrameId': '  ',
      });

      expect(missing, isNotNull);
      expect(missing!.accuracy, ARSensorObservationAccuracy.unknown);
      expect(missing.sourceTimestampNanos, isNull);
      expect(missing.coordinateFrameId, isNull);
      expect(blank!.coordinateFrameId, isNull);
    });
  });
}
