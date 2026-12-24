import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ARDeviceSensorDiagnostics', () {
    final observedAt = DateTime.utc(2026, 12, 24, 10);

    test('parses native availability while leaving heading and calibration unknown', () {
      final diagnostics = ARDeviceSensorDiagnostics.fromMap(
        <String, Object?>{
          'provider': 'arcore',
          'observedAtEpochMillis': observedAt.millisecondsSinceEpoch,
          'sensors': <String, Object?>{
            'accelerometer': 'available',
            'gyroscope': 'unavailable',
            'magnetometer': 'available',
            'rotationVector': 'available',
          },
          'headingReference': 'unknown',
          'calibrationPhase': 'unknown',
        },
      );

      expect(diagnostics.provider, 'arcore');
      expect(diagnostics.observedAt, observedAt);
      expect(
        diagnostics.availabilityOf(ARDeviceSensorKind.accelerometer),
        ARDeviceSensorAvailability.available,
      );
      expect(
        diagnostics.availabilityOf(ARDeviceSensorKind.gyroscope),
        ARDeviceSensorAvailability.unavailable,
      );
      expect(
        diagnostics.availabilityOf(ARDeviceSensorKind.relativeAltimeter),
        ARDeviceSensorAvailability.unknown,
      );
      expect(diagnostics.headingReference, ARHeadingReference.unknown);
      expect(diagnostics.calibrationPhase, ARSensorCalibrationPhase.unknown);
      expect(diagnostics.hasAnyOrientationSensor, isTrue);
    });

    test('unknown provider fields and malformed values fail closed', () {
      final diagnostics = ARDeviceSensorDiagnostics.fromMap(
        <String, Object?>{
          'provider': 'arkit',
          'observedAtEpochMillis': 'not-a-time',
          'sensors': <String, Object?>{
            'magnetometer': 'maybe',
            'accelerometer': true,
          },
          'headingReference': 'trueNorth',
          'calibrationPhase': 'calibrated',
        },
        fallbackObservedAt: observedAt,
      );

      expect(diagnostics.observedAt, observedAt);
      expect(
        diagnostics.availabilityOf(ARDeviceSensorKind.magnetometer),
        ARDeviceSensorAvailability.unknown,
      );
      expect(
        diagnostics.availabilityOf(ARDeviceSensorKind.accelerometer),
        ARDeviceSensorAvailability.unknown,
      );
      // A native response cannot promote an unverified platform compass
      // reference or calibration based only on hardware availability.
      expect(diagnostics.headingReference, ARHeadingReference.trueNorth);
      expect(diagnostics.calibrationPhase, ARSensorCalibrationPhase.calibrated);
    });

    test('round-trips typed sensor states', () {
      final diagnostics = ARDeviceSensorDiagnostics(
        provider: 'arkit',
        observedAt: observedAt,
        sensors: const <ARDeviceSensorKind, ARDeviceSensorAvailability>{
          ARDeviceSensorKind.accelerometer: ARDeviceSensorAvailability.available,
          ARDeviceSensorKind.magnetometer: ARDeviceSensorAvailability.unavailable,
          ARDeviceSensorKind.deviceMotion: ARDeviceSensorAvailability.available,
        },
      );

      final restored = ARDeviceSensorDiagnostics.fromMap(diagnostics.toMap());
      expect(restored.provider, diagnostics.provider);
      expect(restored.observedAt, observedAt);
      expect(restored.sensors, diagnostics.sensors);
      expect(restored.headingReference, ARHeadingReference.unknown);
      expect(restored.calibrationPhase, ARSensorCalibrationPhase.unknown);
    });

    test('missing native response returns unknown rather than false', () {
      final diagnostics = ARDeviceSensorDiagnostics.fromMap(
        null,
        fallbackProvider: 'legacy',
        fallbackObservedAt: observedAt,
      );

      expect(diagnostics.provider, 'legacy');
      expect(diagnostics.observedAt, observedAt);
      expect(
        diagnostics.availabilityOf(ARDeviceSensorKind.magnetometer),
        ARDeviceSensorAvailability.unknown,
      );
      expect(diagnostics.hasAnyOrientationSensor, isFalse);
    });
  });
}
