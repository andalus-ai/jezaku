import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 26, 4);

  List<ARSensorObservation> samples({
    Duration accelOffset = Duration.zero,
    Duration gyroOffset = const Duration(milliseconds: 10),
    Duration magOffset = const Duration(milliseconds: 20),
    int? accelNative = 1000000000,
    int? gyroNative = 1010000000,
    int? magNative = 1020000000,
    ARSensorObservationAccuracy magAccuracy = ARSensorObservationAccuracy.high,
  }) => <ARSensorObservation>[
        ARSensorObservation(
          kind: ARSensorObservationKind.accelerometer,
          observedAt: now.subtract(accelOffset),
          x: 0, y: 0, z: 9.80665,
          unit: ARSensorObservationUnit.metresPerSecondSquared,
          sourceTimestampNanos: accelNative,
        ),
        ARSensorObservation(
          kind: ARSensorObservationKind.gyroscope,
          observedAt: now.subtract(gyroOffset),
          x: 0, y: 0, z: 0,
          unit: ARSensorObservationUnit.radiansPerSecond,
          sourceTimestampNanos: gyroNative,
        ),
        ARSensorObservation(
          kind: ARSensorObservationKind.magnetometer,
          observedAt: now.subtract(magOffset),
          x: 20, y: 3, z: 40,
          unit: ARSensorObservationUnit.microtesla,
          accuracy: magAccuracy,
          sourceTimestampNanos: magNative,
        ),
      ];

  group('ARSensorFusionInputAssessment', () {
    test('accepts fresh synchronized samples with adequate magnetic accuracy', () {
      final result = ARSensorFusionInputAssessment.assess(samples(), now: now);
      expect(result.isUsable, isTrue);
      expect(result.observations, hasLength(3));
      expect(result.wallClockSkew, const Duration(milliseconds: 20));
      expect(result.nativeTimestampSkew, const Duration(milliseconds: 20));
    });

    test('rejects missing and duplicate sensor kinds', () {
      expect(
        ARSensorFusionInputAssessment.assess(samples().take(2).toList(), now: now).reason,
        ARSensorFusionInputReason.missingSensor,
      );
      final duplicate = samples()..add(samples().first);
      expect(
        ARSensorFusionInputAssessment.assess(duplicate, now: now).reason,
        ARSensorFusionInputReason.duplicateSensor,
      );
    });

    test('rejects incorrect units', () {
      final values = samples();
      values[0] = ARSensorObservation(
        kind: ARSensorObservationKind.accelerometer,
        observedAt: now, x: 0, y: 0, z: 1,
        unit: ARSensorObservationUnit.microtesla,
        sourceTimestampNanos: 1000000000,
      );
      expect(
        ARSensorFusionInputAssessment.assess(values, now: now).reason,
        ARSensorFusionInputReason.invalidUnit,
      );
    });

    test('rejects stale and future samples', () {
      expect(
        ARSensorFusionInputAssessment.assess(
          samples(accelOffset: const Duration(seconds: 2)), now: now,
        ).reason,
        ARSensorFusionInputReason.staleObservation,
      );
      expect(
        ARSensorFusionInputAssessment.assess(
          samples(accelOffset: const Duration(milliseconds: -1)), now: now,
        ).reason,
        ARSensorFusionInputReason.futureObservation,
      );
    });

    test('rejects excessive wall-clock and native timestamp skew', () {
      expect(
        ARSensorFusionInputAssessment.assess(
          samples(magOffset: const Duration(milliseconds: 250)), now: now,
        ).reason,
        ARSensorFusionInputReason.excessiveWallClockSkew,
      );
      expect(
        ARSensorFusionInputAssessment.assess(
          samples(magNative: 1400000000), now: now,
        ).reason,
        ARSensorFusionInputReason.excessiveNativeTimestampSkew,
      );
    });

    test('requires native timestamps by default', () {
      expect(
        ARSensorFusionInputAssessment.assess(
          samples(gyroNative: null), now: now,
        ).reason,
        ARSensorFusionInputReason.missingNativeTimestamp,
      );
      expect(
        ARSensorFusionInputAssessment.assess(
          samples(gyroNative: null), now: now, requireNativeTimestamps: false,
        ).isUsable,
        isTrue,
      );
    });

    test('rejects low, unreliable and unknown magnetometer accuracy', () {
      for (final accuracy in <ARSensorObservationAccuracy>[
        ARSensorObservationAccuracy.low,
        ARSensorObservationAccuracy.unreliable,
        ARSensorObservationAccuracy.unknown,
      ]) {
        expect(
          ARSensorFusionInputAssessment.assess(
            samples(magAccuracy: accuracy), now: now,
          ).isUsable,
          isFalse,
        );
      }
    });

    test('accepted sample list is immutable', () {
      final result = ARSensorFusionInputAssessment.assess(samples(), now: now);
      expect(
        () => result.observations.add(result.observations.first),
        throwsUnsupportedError,
      );
    });
  });
}
