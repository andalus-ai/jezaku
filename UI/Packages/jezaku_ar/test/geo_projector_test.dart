import 'dart:math' as math;

import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

void main() {
  const projector = JejakuGeoProjector();
  const origin = JejakuGeoOrigin(
    latitude: -6.9175,
    longitude: 107.6191,
    altitudeMeters: 700,
  );

  test('same coordinate projects to origin', () {
    const anchor = JejakuGeoAnchor(
      id: 'same',
      latitude: -6.9175,
      longitude: 107.6191,
      altitudeMeters: 700,
    );

    expect(
      projector.toLocalPosition(origin: origin, anchor: anchor),
      const ARVector3.zero(),
    );
  });

  test('longitude delta projects east on X axis', () {
    const anchor = JejakuGeoAnchor(
      id: 'east',
      latitude: -6.9175,
      longitude: 107.6192,
      altitudeMeters: 700,
    );

    final position = projector.toLocalPosition(origin: origin, anchor: anchor);

    expect(position.x, greaterThan(0));
    expect(position.y, closeTo(0, 1e-9));
  });

  test('latitude delta projects north onto negative Z axis', () {
    const anchor = JejakuGeoAnchor(
      id: 'north',
      latitude: -6.9174,
      longitude: 107.6191,
      altitudeMeters: 700,
    );

    final position = projector.toLocalPosition(origin: origin, anchor: anchor);

    expect(position.z, lessThan(0));
    expect(position.x.abs(), lessThan(0.001));
  });

  test('altitude delta projects onto Y axis', () {
    const anchor = JejakuGeoAnchor(
      id: 'up',
      latitude: -6.9175,
      longitude: 107.6191,
      altitudeMeters: 712.5,
    );

    final position = projector.toLocalPosition(origin: origin, anchor: anchor);

    expect(position.y, closeTo(12.5, 1e-9));
  });

  test('manual correction offsets are applied in local AR axes', () {
    const anchor = JejakuGeoAnchor(
      id: 'corrected',
      latitude: -6.9175,
      longitude: 107.6191,
      altitudeMeters: 700,
      correctionEastMeters: 1.5,
      correctionNorthMeters: -0.5,
      correctionUpMeters: 0.3,
    );

    final position = projector.toLocalPosition(origin: origin, anchor: anchor);

    expect(position.x, closeTo(1.5, 1e-9));
    expect(position.y, closeTo(0.3, 1e-9));
    expect(position.z, closeTo(0.5, 1e-9));
  });

  test('pose input includes manual correction offsets', () {
    const anchor = JejakuGeoAnchor(
      id: 'corrected_pose',
      latitude: -6.9175,
      longitude: 107.6191,
      altitudeMeters: 700,
      correctionEastMeters: -2,
      correctionNorthMeters: 3,
      correctionUpMeters: 1,
    );

    final pose = projector.toPoseInput(origin: origin, anchor: anchor);

    expect(pose.x, closeTo(-2, 1e-9));
    expect(pose.y, closeTo(1, 1e-9));
    expect(pose.z, closeTo(-3, 1e-9));
  });

  test('heading uses AR convention where north faces forward', () {
    const north = JejakuGeoAnchor(
      id: 'north',
      latitude: -6.9175,
      longitude: 107.6191,
    );
    const east = JejakuGeoAnchor(
      id: 'east',
      latitude: -6.9175,
      longitude: 107.6191,
      headingDegrees: 90,
    );

    final northForward =
        projector.toLocalRotation(north).rotateVector(ARVector3.forward);
    final eastForward =
        projector.toLocalRotation(east).rotateVector(ARVector3.forward);

    expect(northForward.z, closeTo(-1, 1e-9));
    expect(eastForward.x, closeTo(1, 1e-9));
    expect(eastForward.z, closeTo(0, 1e-9));
  });

  test('pose input preserves projected position and quaternion', () {
    const anchor = JejakuGeoAnchor(
      id: 'pose',
      latitude: -6.9175,
      longitude: 107.6191,
      altitudeMeters: 701,
      headingDegrees: 180,
    );

    final pose = projector.toPoseInput(origin: origin, anchor: anchor);

    expect(pose.y, closeTo(1, 1e-9));
    expect(
      math.sqrt(
        pose.qx * pose.qx +
            pose.qy * pose.qy +
            pose.qz * pose.qz +
            pose.qw * pose.qw,
      ),
      closeTo(1, 1e-9),
    );
  });

  group('vertical placement policy', () {
    const policyProjector = JejakuGeoProjector(
      verticalPolicy: ARVerticalPlacementPolicy(),
    );
    const accurateOrigin = JejakuGeoOrigin(
      latitude: -6.9175,
      longitude: 107.6191,
      altitudeMeters: 700,
      altitudeAccuracyMeters: 1,
    );

    JejakuGeoAnchor anchorAt(
      double altitude, {
      Object? accuracy,
      double correctionUp = 0,
    }) {
      return JejakuGeoAnchor(
        id: 'frame',
        latitude: -6.9175,
        longitude: 107.6191,
        altitudeMeters: altitude,
        correctionUpMeters: correctionUp,
        metadata: <String, Object?>{
          if (accuracy != null)
            JejakuGeoAnchor.altitudeAccuracyMetadataKey: accuracy,
        },
      );
    }

    test('without a policy the raw height difference is used', () {
      final position = projector.toLocalPosition(
        origin: origin,
        anchor: anchorAt(710),
      );

      expect(position.y, closeTo(10, 1e-9));
      expect(projector.verticalPlacement(origin: origin, anchor: anchorAt(710)),
          isNull);
      final anchor = anchorAt(710);
      expect(
        identical(projector.anchorForViewer(origin: origin, anchor: anchor),
            anchor),
        isTrue,
      );
    });

    test('unknown accuracies put a nearby-height frame at the viewer', () {
      final position = policyProjector.toLocalPosition(
        origin: origin,
        anchor: anchorAt(710),
      );

      expect(position.y, closeTo(0, 1e-9));
    });

    test('two good fixes keep a real height difference, less the error', () {
      final position = policyProjector.toLocalPosition(
        origin: accurateOrigin,
        anchor: anchorAt(704, accuracy: 1),
      );

      expect(position.y, closeTo(4 - math.sqrt(2), 1e-9));
    });

    test('a manual up correction is added after the policy', () {
      final position = policyProjector.toLocalPosition(
        origin: origin,
        anchor: anchorAt(710, correctionUp: 0.5),
      );

      expect(position.y, closeTo(0.5, 1e-9));
    });

    test('pose input and distance follow the same placement', () {
      final anchor = anchorAt(710);

      final pose = policyProjector.toPoseInput(origin: origin, anchor: anchor);
      final distance = policyProjector.distanceMeters(
        origin: origin,
        anchor: anchor,
      );

      expect(pose.y, closeTo(0, 1e-9));
      expect(distance, closeTo(0, 1e-9));
    });

    test('a frame with no height is placed at the viewer, not at sea level', () {
      final position = policyProjector.toLocalPosition(
        origin: origin,
        anchor: anchorAt(0),
      );

      expect(position.y, closeTo(0, 1e-9));
      expect(
        policyProjector
            .verticalPlacement(origin: origin, anchor: anchorAt(0))!
            .heightKnown,
        isFalse,
      );
    });

    test('horizontal position and rotation do not change', () {
      const east = JejakuGeoAnchor(
        id: 'east',
        latitude: -6.9175,
        longitude: 107.6192,
        altitudeMeters: 710,
        headingDegrees: 90,
      );

      final raw = projector.toLocalPosition(origin: origin, anchor: east);
      final adjusted =
          policyProjector.toLocalPosition(origin: origin, anchor: east);

      expect(adjusted.x, closeTo(raw.x, 1e-9));
      expect(adjusted.z, closeTo(raw.z, 1e-9));
      final rawRotation = projector.toLocalRotation(east);
      final adjustedRotation = policyProjector.toLocalRotation(east);
      expect(adjustedRotation.x, rawRotation.x);
      expect(adjustedRotation.y, rawRotation.y);
      expect(adjustedRotation.z, rawRotation.z);
      expect(adjustedRotation.w, rawRotation.w);
    });

    test('a viewer altitude that is not finite leaves the anchor alone', () {
      const broken = JejakuGeoOrigin(
        latitude: -6.9175,
        longitude: 107.6191,
        altitudeMeters: double.nan,
      );
      final anchor = anchorAt(710);

      expect(
        identical(
          policyProjector.anchorForViewer(origin: broken, anchor: anchor),
          anchor,
        ),
        isTrue,
      );
    });
  });

  group('altitude accuracy on anchors and origins', () {
    JejakuGeoAnchor withMetadata(Object? value) => JejakuGeoAnchor(
          id: 'a',
          latitude: 1,
          longitude: 2,
          altitudeMeters: 3,
          metadata: <String, Object?>{
            JejakuGeoAnchor.altitudeAccuracyMetadataKey: value,
          },
        );

    test('reads a positive finite number from the metadata', () {
      expect(withMetadata(4).altitudeAccuracyMeters, 4.0);
      expect(withMetadata(2.5).altitudeAccuracyMeters, 2.5);
    });

    test('anything else is unknown', () {
      for (final bad in <Object?>[
        null,
        0,
        -1,
        double.nan,
        double.infinity,
        '4',
        true,
      ]) {
        expect(withMetadata(bad).altitudeAccuracyMeters, isNull, reason: '$bad');
      }
      expect(
        const JejakuGeoAnchor(id: 'a', latitude: 1, longitude: 2)
            .altitudeAccuracyMeters,
        isNull,
      );
    });

    test('an origin made from an anchor carries its accuracy', () {
      final origin = JejakuGeoOrigin.fromAnchor(withMetadata(6));

      expect(origin.altitudeAccuracyMeters, 6.0);
      expect(
        const JejakuGeoOrigin(latitude: 1, longitude: 2).altitudeAccuracyMeters,
        isNull,
      );
    });
  });
}
