import 'package:flutter_test/flutter_test.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

void main() {
  final observedAt = DateTime.utc(2026, 12, 23, 8);

  test('round trips full spatial evidence when precise location is opted in', () {
    final metadata = JejakuSpatialCaptureMetadata(
      observedAt: observedAt,
      source: 'arcore_geospatial',
      coordinateFrame: JejakuCaptureCoordinateFrame.wgs84,
      latitude: -6.2,
      longitude: 106.8,
      horizontalUncertaintyMeters: 1.2,
      altitudeMeters: 12.5,
      altitudeReference: JejakuCaptureAltitudeReference.ellipsoid,
      verticalUncertaintyMeters: 2.4,
      headingDegrees: 181.5,
      headingReference: JejakuCaptureHeadingReference.trueNorth,
      headingUncertaintyDegrees: 1.1,
      magneticDeclinationDegrees: -0.8,
      declinationApplied: true,
      declinationModel: 'WMM-2025',
      declinationObservedAt: observedAt,
    );

    final restored = JejakuSpatialCaptureMetadata.fromMap(
      metadata.toMap(includePreciseLocation: true),
    );

    expect(restored, metadata);
    expect(restored.hasPreciseLocation, isTrue);
    expect(restored.hasKnownHorizontalAccuracy(), isTrue);
  });

  test('default serialization retains evidence but omits precise location', () {
    final metadata = JejakuSpatialCaptureMetadata(
      observedAt: observedAt,
      source: 'gps',
      coordinateFrame: JejakuCaptureCoordinateFrame.wgs84,
      latitude: -6.2,
      longitude: 106.8,
      horizontalUncertaintyMeters: 8,
      altitudeMeters: 12,
      altitudeReference: JejakuCaptureAltitudeReference.unknown,
    );

    final map = metadata.toMap();

    expect(map.containsKey('latitude'), isFalse);
    expect(map.containsKey('longitude'), isFalse);
    expect(map.containsKey('altitudeMeters'), isFalse);
    expect(map['horizontalUncertaintyMeters'], 8);
    expect(
      JejakuSpatialCaptureMetadata.fromMap(map).hasPreciseLocation,
      isFalse,
    );
  });

  test('rejects coordinate frame mismatch and incomplete coordinates', () {
    expect(
      () => JejakuSpatialCaptureMetadata(
        observedAt: observedAt,
        source: 'gps',
        latitude: -6.2,
      ),
      throwsArgumentError,
    );
    expect(
      () => JejakuSpatialCaptureMetadata(
        observedAt: observedAt,
        source: 'arcore',
        coordinateFrame: JejakuCaptureCoordinateFrame.arSession,
        latitude: -6.2,
        longitude: 106.8,
      ),
      throwsArgumentError,
    );
  });

  test('rejects unsupported heading corrections that could be double applied',
      () {
    expect(
      () => JejakuSpatialCaptureMetadata(
        observedAt: observedAt,
        source: 'compass',
        headingDegrees: 90,
        headingReference: JejakuCaptureHeadingReference.magneticNorth,
        magneticDeclinationDegrees: 2,
        declinationApplied: true,
      ),
      throwsArgumentError,
    );
  });

  test('rejects invalid uncertainties and non-normalized headings', () {
    expect(
      () => JejakuSpatialCaptureMetadata(
        observedAt: observedAt,
        source: 'gps',
        horizontalUncertaintyMeters: -1,
      ),
      throwsArgumentError,
    );
    expect(
      () => JejakuSpatialCaptureMetadata(
        observedAt: observedAt,
        source: 'compass',
        headingDegrees: 360,
      ),
      throwsArgumentError,
    );
  });
}
