import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 24, 10);

  group('ARHeadingObservation', () {
    test('normalizes headings and preserves the north reference', () {
      final heading = ARHeadingObservation(
        headingDegrees: -10,
        reference: ARHeadingReference.magneticNorth,
        source: 'phone_compass',
        observedAt: now,
        uncertaintyDegrees: 2,
      );

      expect(heading.headingDegrees, 350);
      expect(heading.reference, ARHeadingReference.magneticNorth);
      expect(ARHeadingObservation.fromMap(heading.toMap()).headingDegrees, 350);
    });

    test('applies declination once and combines uncertainty conservatively', () {
      final magnetic = ARHeadingObservation(
        headingDegrees: 350,
        reference: ARHeadingReference.magneticNorth,
        source: 'phone_compass',
        observedAt: now,
        uncertaintyDegrees: 2,
      );

      final corrected = magnetic.toTrueNorth(
        declinationDegrees: 10,
        model: 'WMM-2025',
        modelUncertaintyDegrees: 0.5,
      );

      expect(corrected?.headingDegrees, 0);
      expect(corrected?.reference, ARHeadingReference.trueNorth);
      expect(corrected?.declinationModel, 'WMM-2025');
      expect(corrected?.uncertaintyDegrees, 2.5);
      expect(
        ARHeadingObservation(
          headingDegrees: 10,
          reference: ARHeadingReference.unknown,
          source: 'unknown_compass',
          observedAt: now,
        ).toTrueNorth(
          declinationDegrees: 1,
          model: 'WMM-2025',
          modelUncertaintyDegrees: 0.2,
        ),
        isNull,
      );
    });
  });

  group('ARAltitudeObservation', () {
    test('only compares values with the same known datum', () {
      final ellipsoid = ARAltitudeObservation(
        meters: 12,
        datum: ARAltitudeDatum.wgs84Ellipsoid,
        source: 'gnss',
        observedAt: now,
        verticalUncertaintyMeters: 8,
      );
      final msl = ARAltitudeObservation(
        meters: 7,
        datum: ARAltitudeDatum.orthometricMeanSeaLevel,
        source: 'barometric_gnss',
        observedAt: now,
      );
      final unknown = ARAltitudeObservation(
        meters: 12,
        datum: ARAltitudeDatum.unknown,
        source: 'legacy',
        observedAt: now,
      );

      expect(ellipsoid.canCompareDirectlyWith(msl), isFalse);
      expect(ellipsoid.canCompareDirectlyWith(unknown), isFalse);
      expect(ellipsoid.canCompareDirectlyWith(ellipsoid), isTrue);
      expect(
        ARAltitudeObservation.fromMap(unknown.toMap()).datum,
        ARAltitudeDatum.unknown,
      );
    });
  });

  group('ARSensorCalibration', () {
    test('requires calibrated, fresh, unexpired evidence', () {
      final calibration = ARSensorCalibration(
        phase: ARSensorCalibrationPhase.calibrated,
        source: 'android_sensor_status',
        observedAt: now,
        expiresAt: now.add(const Duration(minutes: 5)),
      );

      expect(calibration.isUsableAt(now), isTrue);
      expect(
        calibration.isUsableAt(now.add(const Duration(minutes: 6))),
        isFalse,
      );
      expect(
        ARSensorCalibration(
          phase: ARSensorCalibrationPhase.degraded,
          source: 'ios_compass',
          observedAt: now,
        ).isUsableAt(now),
        isFalse,
      );
    });

    test('rejects future calibration evidence', () {
      final calibration = ARSensorCalibration(
        phase: ARSensorCalibrationPhase.calibrated,
        source: 'sensor',
        observedAt: now.add(const Duration(seconds: 1)),
      );

      expect(calibration.isUsableAt(now), isFalse);
    });
  });

  group('ARHeadingFusion', () {
    ARHeadingObservation sample(double degrees, String source) =>
        ARHeadingObservation(
          headingDegrees: degrees,
          reference: ARHeadingReference.trueNorth,
          source: source,
          observedAt: now,
          uncertaintyDegrees: 2,
        );

    test('uses circular mean around north without shrinking uncertainty', () {
      final result = const ARHeadingFusion().assess(
        <ARHeadingObservation>[
          sample(359, 'sensor_a'),
          sample(1, 'sensor_b'),
        ],
        now: now,
      );

      expect(result.isUsable, isTrue);
      expect(result.headingDegrees, closeTo(0, 0.01));
      expect(result.reference, ARHeadingReference.trueNorth);
      expect(result.uncertaintyDegrees, greaterThanOrEqualTo(2));
    });

    test('rejects unknown and mixed north references', () {
      final unknown = ARHeadingObservation(
        headingDegrees: 10,
        reference: ARHeadingReference.unknown,
        source: 'unknown',
        observedAt: now,
        uncertaintyDegrees: 1,
      );
      final magnetic = ARHeadingObservation(
        headingDegrees: 10,
        reference: ARHeadingReference.magneticNorth,
        source: 'compass',
        observedAt: now,
        uncertaintyDegrees: 1,
      );

      expect(
        const ARHeadingFusion().assess(<ARHeadingObservation>[unknown], now: now).reason,
        ARHeadingFusionReason.unknownReference,
      );
      expect(
        const ARHeadingFusion().assess(
          <ARHeadingObservation>[sample(10, 'true'), magnetic],
          now: now,
        ).reason,
        ARHeadingFusionReason.mixedReferences,
      );
    });

    test('rejects stale, future, unsynchronized and disagreeing samples', () {
      final fusion = const ARHeadingFusion();
      expect(
        fusion.assess(
          <ARHeadingObservation>[
            ARHeadingObservation(
              headingDegrees: 10,
              reference: ARHeadingReference.trueNorth,
              source: 'old',
              observedAt: now.subtract(const Duration(seconds: 5)),
              uncertaintyDegrees: 1,
            ),
          ],
          now: now,
        ).reason,
        ARHeadingFusionReason.staleObservation,
      );
      expect(
        fusion.assess(
          <ARHeadingObservation>[
            ARHeadingObservation(
              headingDegrees: 10,
              reference: ARHeadingReference.trueNorth,
              source: 'future',
              observedAt: now.add(const Duration(seconds: 1)),
              uncertaintyDegrees: 1,
            ),
          ],
          now: now,
        ).reason,
        ARHeadingFusionReason.futureObservation,
      );
      expect(
        fusion.assess(
          <ARHeadingObservation>[
            sample(10, 'a'),
            ARHeadingObservation(
              headingDegrees: 11,
              reference: ARHeadingReference.trueNorth,
              source: 'b',
              observedAt: now.subtract(const Duration(seconds: 1)),
              uncertaintyDegrees: 1,
            ),
          ],
          now: now,
        ).reason,
        ARHeadingFusionReason.excessiveTimeSkew,
      );
      expect(
        fusion.assess(
          <ARHeadingObservation>[sample(0, 'a'), sample(90, 'b')],
          now: now,
        ).reason,
        ARHeadingFusionReason.excessiveDisagreement,
      );
    });

    test('rejects missing uncertainty instead of assuming zero error', () {
      final missing = ARHeadingObservation(
        headingDegrees: 10,
        reference: ARHeadingReference.trueNorth,
        source: 'compass',
        observedAt: now,
      );

      expect(
        const ARHeadingFusion().assess(
          <ARHeadingObservation>[missing],
          now: now,
        ).reason,
        ARHeadingFusionReason.missingUncertainty,
      );
    });
  });
}
