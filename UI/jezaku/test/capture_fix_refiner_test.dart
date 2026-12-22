import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/services/capture_fix_refiner.dart';

CaptureLocationFix _fix({
  double latitude = -6.9175,
  double longitude = 107.6191,
  double altitude = 714,
  double accuracy = 4,
  double? altitudeAccuracy,
}) {
  return CaptureLocationFix(
    latitude: latitude,
    longitude: longitude,
    altitudeMeters: altitude,
    gpsAccuracyMeters: accuracy,
    altitudeAccuracyMeters: altitudeAccuracy,
  );
}

/// About one metre of latitude.
const _oneMetre = 1 / 111320;

void main() {
  group('LocationFixCollector', () {
    test('has nothing before the first fix', () {
      final collector = LocationFixCollector();
      expect(collector.refined, isNull);
      expect(collector.isSettled, isFalse);
    });

    test('a single fix is returned as it is', () {
      final collector = LocationFixCollector()..add(_fix(accuracy: 5));
      final refined = collector.refined!;
      expect(refined.latitude, closeTo(-6.9175, 1e-9));
      expect(refined.longitude, closeTo(107.6191, 1e-9));
      expect(refined.gpsAccuracyMeters, 5);
    });

    test('the better fix wins over an earlier poor one', () {
      final collector = LocationFixCollector()
        ..add(_fix(latitude: -6.90, accuracy: 40))
        ..add(_fix(accuracy: 4));
      final refined = collector.refined!;
      expect(refined.latitude, closeTo(-6.9175, 1e-9));
      expect(refined.gpsAccuracyMeters, 4);
    });

    test('fixes that agree are averaged, and the accuracy is not improved',
        () {
      final collector = LocationFixCollector()
        ..add(_fix(accuracy: 4))
        ..add(_fix(latitude: -6.9175 + _oneMetre, accuracy: 4));
      final refined = collector.refined!;
      expect(refined.latitude, closeTo(-6.9175 + _oneMetre / 2, 1e-9));
      expect(refined.gpsAccuracyMeters, 4);
    });

    test('a more accurate fix weighs more', () {
      final collector = LocationFixCollector()
        ..add(_fix(accuracy: 2))
        ..add(_fix(latitude: -6.9175 + _oneMetre, accuracy: 4));
      // Weights are 1/4 and 1/16: the first counts four times as much.
      expect(
        collector.refined!.latitude,
        closeTo(-6.9175 + _oneMetre * 0.2, 1e-9),
      );
      expect(collector.refined!.gpsAccuracyMeters, 2);
    });

    test('a fix far from the best one is left out even if it claims accuracy',
        () {
      final collector = LocationFixCollector()
        ..add(_fix(accuracy: 2))
        ..add(_fix(latitude: -6.9175 + 50 * _oneMetre, accuracy: 2.5));
      expect(collector.refined!.latitude, closeTo(-6.9175, 1e-9));
    });

    test('a later fix wins a tie', () {
      final collector = LocationFixCollector()
        ..add(_fix(accuracy: 3))
        ..add(_fix(latitude: -6.9175 + 100 * _oneMetre, accuracy: 3));
      expect(
        collector.refined!.latitude,
        closeTo(-6.9175 + 100 * _oneMetre, 1e-9),
      );
    });

    test('a fix with no accuracy never beats one that has it', () {
      final collector = LocationFixCollector()
        ..add(_fix(accuracy: 0, latitude: -6.0))
        ..add(_fix(accuracy: double.nan, latitude: -5.0))
        ..add(_fix(accuracy: 30));
      expect(collector.refined!.latitude, closeTo(-6.9175, 1e-9));
      expect(collector.refined!.gpsAccuracyMeters, 30);
    });

    test('only unknown accuracies are reported as 100 m', () {
      final collector = LocationFixCollector()..add(_fix(accuracy: 0));
      expect(
        collector.refined!.gpsAccuracyMeters,
        LocationFixCollector.unknownAccuracyMeters,
      );
    });

    test('settles at the target accuracy and not before', () {
      final collector = LocationFixCollector()..add(_fix(accuracy: 3.1));
      expect(collector.isSettled, isFalse);
      collector.add(_fix(accuracy: 3));
      expect(collector.isSettled, isTrue);
    });

    test('ignores fixes without a usable position', () {
      final collector = LocationFixCollector()
        ..add(_fix(latitude: double.nan))
        ..add(_fix(longitude: double.infinity))
        ..add(_fix(latitude: 95))
        ..add(_fix(longitude: -181));
      expect(collector.length, 0);
      expect(collector.refined, isNull);
    });

    test('keeps only the newest maxFixes', () {
      final collector = LocationFixCollector(maxFixes: 2)
        ..add(_fix(accuracy: 1, latitude: -1))
        ..add(_fix(accuracy: 9))
        ..add(_fix(accuracy: 9));
      expect(collector.length, 2);
      // The very good first fix was pushed out.
      expect(collector.refined!.gpsAccuracyMeters, 9);
    });

    group('altitude', () {
      test('is averaged on its own accuracy', () {
        final collector = LocationFixCollector()
          ..add(_fix(accuracy: 3, altitude: 700, altitudeAccuracy: 2))
          ..add(_fix(accuracy: 3, altitude: 720, altitudeAccuracy: 4));
        final refined = collector.refined!;
        // Weights 1/4 and 1/16: 700 * 0.8 + 720 * 0.2.
        expect(refined.altitudeMeters, closeTo(704, 1e-9));
        expect(refined.altitudeAccuracyMeters, 2);
      });

      test('is unknown when no fix knew its accuracy', () {
        final collector = LocationFixCollector()
          ..add(_fix(altitude: 700))
          ..add(_fix(altitude: 710));
        final refined = collector.refined!;
        expect(refined.altitudeMeters, closeTo(705, 1e-6));
        expect(refined.altitudeAccuracyMeters, isNull);
      });

      test('a known accuracy outweighs an unknown one', () {
        final collector = LocationFixCollector()
          ..add(_fix(altitude: 700, altitudeAccuracy: 3))
          ..add(_fix(altitude: 900));
        expect(collector.refined!.altitudeMeters, closeTo(700, 0.01));
      });
    });
  });

  group('estimateHeading', () {
    test('is null without a usable sample', () {
      expect(estimateHeading(const []), isNull);
      expect(estimateHeading([double.nan, double.infinity]), isNull);
    });

    test('one sample has a heading but no spread', () {
      final estimate = estimateHeading([123])!;
      expect(estimate.headingDegrees, closeTo(123, 1e-9));
      expect(estimate.spreadDegrees, isNull);
      expect(estimate.sampleCount, 1);
    });

    test('averages across north instead of pointing south', () {
      final estimate = estimateHeading([359, 1])!;
      expect(angularDifferenceDegrees(estimate.headingDegrees, 0), lessThan(0.01));
      expect(estimate.spreadDegrees, closeTo(1, 0.01));
    });

    test('never answers 360', () {
      for (final samples in [
        [359.9999999, 0.0000001],
        [359.0, 1.0],
        [359.5, 0.5, 0.0],
      ]) {
        final heading = estimateHeading(samples)!.headingDegrees;
        expect(heading >= 0 && heading < 360, isTrue, reason: '$samples');
      }
    });

    test('drops a spike and reports the steady spread', () {
      final estimate = estimateHeading([90, 91, 89, 90, 200])!;
      expect(estimate.sampleCount, 4);
      expect(estimate.headingDegrees, closeTo(90, 0.2));
      expect(estimate.spreadDegrees, lessThan(1.5));
    });

    test('a swinging compass has a large spread', () {
      final estimate = estimateHeading([10, 40, 70, 25, 55, 85, 15, 60])!;
      expect(estimate.spreadDegrees, greaterThan(15));
    });

    test('keeps everything when dropping spikes would leave too little', () {
      final estimate = estimateHeading([0, 120, 240])!;
      expect(estimate.sampleCount, 3);
    });
  });

  test('angularDifferenceDegrees is the short way round', () {
    expect(angularDifferenceDegrees(350, 10), closeTo(20, 1e-9));
    expect(angularDifferenceDegrees(10, 350), closeTo(20, 1e-9));
    expect(angularDifferenceDegrees(0, 180), closeTo(180, 1e-9));
    expect(angularDifferenceDegrees(90, 90), 0);
  });

  group('meanAcceleration', () {
    test('averages the samples', () {
      final mean = meanAcceleration([
        (x: 1.0, y: 2.0, z: 9.0),
        (x: 3.0, y: 4.0, z: 11.0),
      ])!;
      expect(mean.x, 2);
      expect(mean.y, 3);
      expect(mean.z, 10);
    });

    test('skips non-finite samples and is null for none', () {
      expect(
        meanAcceleration([
          (x: double.nan, y: 1.0, z: 1.0),
          (x: 2.0, y: 2.0, z: 2.0),
        ])!.x,
        2,
      );
      expect(meanAcceleration(const []), isNull);
      expect(meanAcceleration([(x: double.nan, y: 0.0, z: 0.0)]), isNull);
    });
  });
}
