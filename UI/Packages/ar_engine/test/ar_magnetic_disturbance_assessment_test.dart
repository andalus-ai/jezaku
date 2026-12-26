import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 26, 4);

  List<ARSensorObservation> window({
    List<double>? magnitudes,
    Duration age = Duration.zero,
    ARSensorObservationAccuracy accuracy = ARSensorObservationAccuracy.high,
  }) =>
      (magnitudes ?? List<double>.filled(6, 50)).map((magnitude) {
        return ARSensorObservation(
          kind: ARSensorObservationKind.magnetometer,
          observedAt: now.subtract(age),
          x: magnitude,
          y: 0,
          z: 0,
          unit: ARSensorObservationUnit.microtesla,
          accuracy: accuracy,
        );
      }).toList();

  group('ARMagneticDisturbanceAssessment', () {
    test('accepts a stable in-range magnitude window', () {
      final result = ARMagneticDisturbanceAssessment.assess(
        window(magnitudes: <double>[49, 50, 51, 50, 50, 49]),
        now: now,
      );
      expect(result.state, ARMagneticDisturbanceState.nominal);
      expect(result.reason, ARMagneticDisturbanceReason.assessed);
      expect(result.isUsable, isTrue);
      expect(result.medianMagnitudeMicrotesla, 50);
    });

    test('detects a field magnitude outside the screening range', () {
      final result = ARMagneticDisturbanceAssessment.assess(
        window(magnitudes: List<double>.filled(6, 100)),
        now: now,
      );
      expect(result.state, ARMagneticDisturbanceState.disturbed);
      expect(
        result.reason,
        ARMagneticDisturbanceReason.fieldMagnitudeOutOfRange,
      );
      expect(result.isUsable, isFalse);
    });

    test('detects temporal magnitude instability', () {
      final result = ARMagneticDisturbanceAssessment.assess(
        window(magnitudes: <double>[40, 50, 60, 50, 50, 50]),
        now: now,
      );
      expect(result.state, ARMagneticDisturbanceState.disturbed);
      expect(result.reason, ARMagneticDisturbanceReason.unstableMagnitude);
      expect(result.maximumDeviationMicrotesla, 10);
    });

    test('returns unknown for insufficient samples', () {
      final result = ARMagneticDisturbanceAssessment.assess(
        window().take(4).toList(),
        now: now,
      );
      expect(result.state, ARMagneticDisturbanceState.unknown);
      expect(result.reason, ARMagneticDisturbanceReason.insufficientSamples);
    });

    test('rejects wrong sensor kind and unit', () {
      final sample = window().first;
      final wrongKind = ARSensorObservation(
        kind: ARSensorObservationKind.gyroscope,
        observedAt: now,
        x: 0, y: 0, z: 50,
        unit: ARSensorObservationUnit.microtesla,
        accuracy: ARSensorObservationAccuracy.high,
      );
      expect(
        ARMagneticDisturbanceAssessment.assess(
          <ARSensorObservation>[...window().take(5), wrongKind],
          now: now,
        ).reason,
        ARMagneticDisturbanceReason.invalidUnit,
      );
      final wrongUnit = ARSensorObservation(
        kind: sample.kind,
        observedAt: now,
        x: 50, y: 0, z: 0,
        unit: ARSensorObservationUnit.radiansPerSecond,
        accuracy: ARSensorObservationAccuracy.high,
      );
      expect(
        ARMagneticDisturbanceAssessment.assess(
          <ARSensorObservation>[...window().take(5), wrongUnit],
          now: now,
        ).reason,
        ARMagneticDisturbanceReason.invalidUnit,
      );
    });

    test('rejects future and stale samples', () {
      expect(
        ARMagneticDisturbanceAssessment.assess(
          window(age: const Duration(milliseconds: -1)),
          now: now,
        ).reason,
        ARMagneticDisturbanceReason.futureObservation,
      );
      expect(
        ARMagneticDisturbanceAssessment.assess(
          window(age: const Duration(seconds: 1)),
          now: now,
        ).reason,
        ARMagneticDisturbanceReason.staleObservation,
      );
    });

    test('unknown or low magnetometer accuracy fails closed', () {
      for (final accuracy in <ARSensorObservationAccuracy>[
        ARSensorObservationAccuracy.unknown,
        ARSensorObservationAccuracy.low,
        ARSensorObservationAccuracy.unreliable,
      ]) {
        expect(
          ARMagneticDisturbanceAssessment.assess(
            window(accuracy: accuracy),
            now: now,
          ).state,
          ARMagneticDisturbanceState.unknown,
        );
      }
    });

    test('rejects non-finite vectors', () {
      final values = window();
      values[0] = ARSensorObservation(
        kind: ARSensorObservationKind.magnetometer,
        observedAt: now,
        x: double.nan, y: 0, z: 0,
        unit: ARSensorObservationUnit.microtesla,
        accuracy: ARSensorObservationAccuracy.high,
      );
      expect(
        ARMagneticDisturbanceAssessment.assess(values, now: now).reason,
        ARMagneticDisturbanceReason.nonFiniteValues,
      );
    });

    test('rejects invalid caller thresholds', () {
      expect(
        () => ARMagneticDisturbanceAssessment.assess(
          window(),
          now: now,
          minimumSamples: 2,
        ),
        throwsArgumentError,
      );
    });
  });
}
