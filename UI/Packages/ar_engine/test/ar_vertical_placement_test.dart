import 'dart:math' as math;

import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const policy = ARVerticalPlacementPolicy();

  ARVerticalPlacement resolve({
    double anchor = 710,
    double? anchorAccuracy,
    double viewer = 700,
    double? viewerAccuracy,
    ARVerticalPlacementPolicy using = policy,
  }) {
    return using.resolve(
      anchorAltitudeMeters: anchor,
      anchorAccuracyMeters: anchorAccuracy,
      viewerAltitudeMeters: viewer,
      viewerAccuracyMeters: viewerAccuracy,
    );
  }

  group('ARVerticalPlacementPolicy', () {
    test('a good pair of heights keeps most of a real difference', () {
      final result = resolve(
        anchor: 704,
        anchorAccuracy: 1,
        viewerAccuracy: 1,
      );

      expect(result.heightKnown, isTrue);
      expect(result.accuracyKnown, isTrue);
      expect(result.rawOffsetMeters, 4);
      expect(result.uncertaintyMeters, closeTo(math.sqrt(2), 1e-12));
      expect(result.offsetMeters, closeTo(4 - math.sqrt(2), 1e-12));
      expect(result.quality, ARVerticalPlacementQuality.trusted);
      expect(result.effectiveAltitudeMeters(700), closeTo(702.586, 1e-3));
    });

    test('a difference inside the combined error is treated as zero', () {
      final result = resolve(
        anchor: 703,
        anchorAccuracy: 5,
        viewerAccuracy: 5,
      );

      expect(result.rawOffsetMeters, 3);
      expect(result.offsetMeters, 0);
      expect(result.quality, ARVerticalPlacementQuality.rough);
      expect(result.effectiveAltitudeMeters(700), 700);
    });

    test('a difference far beyond the error survives, on either side', () {
      final above = resolve(anchor: 740);
      final below = resolve(anchor: 660);

      // 10 m assumed each side: combined error sqrt(200).
      expect(above.offsetMeters, closeTo(40 - math.sqrt(200), 1e-12));
      expect(below.offsetMeters, closeTo(-(40 - math.sqrt(200)), 1e-12));
      expect(above.accuracyKnown, isFalse);
      expect(above.quality, ARVerticalPlacementQuality.unreliable);
    });

    test('never grows a difference or flips its sign', () {
      for (var raw = -80.0; raw <= 80.0; raw += 0.7) {
        for (final accuracy in <double?>[null, 0.2, 1, 3, 8, 30]) {
          final result = resolve(
            anchor: 700 + raw,
            anchorAccuracy: accuracy,
            viewerAccuracy: accuracy,
          );
          expect(result.offsetMeters.abs(), lessThanOrEqualTo(raw.abs()));
          expect(result.offsetMeters * raw, greaterThanOrEqualTo(0));
        }
      }
    });

    test('a dead zone of zero keeps the raw difference', () {
      final result = resolve(
        anchor: 712.5,
        using: const ARVerticalPlacementPolicy(deadZoneSigmas: 0),
      );

      expect(result.offsetMeters, 12.5);
      expect(result.offsetMeters, result.rawOffsetMeters);
    });

    test('missing accuracy uses the assumed value, one side at a time', () {
      final oneSide = resolve(anchorAccuracy: 2);

      expect(oneSide.accuracyKnown, isFalse);
      expect(oneSide.uncertaintyMeters, closeTo(math.sqrt(4 + 100), 1e-12));
    });

    test('invalid accuracies count as not reported', () {
      for (final bad in <double>[0, -3, double.nan, double.infinity]) {
        final result = resolve(anchorAccuracy: bad, viewerAccuracy: bad);

        expect(result.accuracyKnown, isFalse, reason: '$bad');
        expect(result.uncertaintyMeters, closeTo(math.sqrt(200), 1e-12));
      }
    });

    test('an accuracy better than the floor is raised to it', () {
      final result = resolve(anchorAccuracy: 0.05, viewerAccuracy: 0.1);

      expect(result.uncertaintyMeters, closeTo(math.sqrt(0.5), 1e-12));
    });

    test('height 0.0 with no accuracy is a missing height, not sea level', () {
      final result = resolve(anchor: 0, viewer: 700);

      expect(result.heightKnown, isFalse);
      expect(result.rawOffsetMeters, 0);
      expect(result.offsetMeters, 0);
      expect(result.quality, ARVerticalPlacementQuality.unreliable);
      expect(result.effectiveAltitudeMeters(700), 700);
      // Same on the viewer's side.
      expect(resolve(anchor: 700, viewer: 0).heightKnown, isFalse);
    });

    test('height 0.0 with a reported accuracy is a real height', () {
      final result = resolve(
        anchor: 0,
        anchorAccuracy: 3,
        viewer: 5,
        viewerAccuracy: 3,
      );

      expect(result.heightKnown, isTrue);
      expect(result.rawOffsetMeters, -5);
    });

    test('a height that is not finite is a missing height', () {
      expect(resolve(anchor: double.nan).heightKnown, isFalse);
      expect(resolve(viewer: double.infinity).heightKnown, isFalse);
      expect(resolve(anchor: double.negativeInfinity).offsetMeters, 0);
    });

    test('quality follows the combined error', () {
      expect(
        resolve(anchorAccuracy: 2, viewerAccuracy: 2).quality,
        ARVerticalPlacementQuality.trusted,
      );
      expect(
        resolve(anchorAccuracy: 3, viewerAccuracy: 3).quality,
        ARVerticalPlacementQuality.rough,
      );
      expect(
        resolve(anchorAccuracy: 8, viewerAccuracy: 8).quality,
        ARVerticalPlacementQuality.unreliable,
      );
    });

    test('thresholds can be tuned', () {
      const strict = ARVerticalPlacementPolicy(
        trustedUncertaintyMeters: 1,
        roughUncertaintyMeters: 2,
        unknownAccuracyMeters: 4,
      );

      expect(
        resolve(anchorAccuracy: 2, viewerAccuracy: 2, using: strict).quality,
        ARVerticalPlacementQuality.unreliable,
      );
      expect(
        resolve(anchorAccuracy: 1, viewerAccuracy: 1, using: strict).quality,
        ARVerticalPlacementQuality.rough,
      );
      expect(
        resolve(using: strict).uncertaintyMeters,
        closeTo(math.sqrt(32), 1e-12),
      );
    });

    test('toMap names every field', () {
      final map = resolve(
        anchor: 705,
        anchorAccuracy: 1,
        viewerAccuracy: 1,
      ).toMap();

      expect(
        map.keys,
        unorderedEquals(<String>[
          'rawOffsetMeters',
          'offsetMeters',
          'uncertaintyMeters',
          'quality',
          'heightKnown',
          'accuracyKnown',
        ]),
      );
      expect(map['quality'], 'trusted');
      expect(map['heightKnown'], true);
    });
  });
}
