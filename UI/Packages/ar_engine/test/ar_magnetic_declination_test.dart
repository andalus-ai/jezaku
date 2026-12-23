import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reference values were produced with the independent `pygeomag` 1.1.0
/// library and the same WMM_2025.COF file (not with this implementation).
/// Seattle 2025.25 → 15.0656° is also the worked example in its docs.
void main() {
  const model = ARMagneticDeclinationModel.wmm2025;

  group('ARMagneticDeclinationModel reference values', () {
    final cases = <({
      String name,
      double lat,
      double lon,
      DateTime at,
      double declination,
      double horizontal,
      double uncertainty,
    })>[
      (
        name: 'Seattle',
        lat: 47.6205,
        lon: -122.3493,
        at: DateTime.utc(2025, 4, 2, 6),
        declination: 15.065629638512593,
        horizontal: 19065.064833772303,
        uncertainty: 0.38513782262541846,
      ),
      (
        name: 'Jakarta',
        lat: -6.2,
        lon: 106.8,
        at: DateTime.utc(2026, 12, 24),
        declination: 0.6519415155525173,
        horizontal: 38907.34900679253,
        uncertainty: 0.2949313317804868,
      ),
      (
        name: 'Gulf of Guinea at epoch',
        lat: 0,
        lon: 0,
        at: DateTime.utc(2025),
        declination: -4.016243861527629,
        horizontal: 27521.51509372272,
        uncertainty: 0.32609997441731714,
      ),
      (
        name: 'Tokyo',
        lat: 35,
        lon: 139,
        at: DateTime.utc(2026, 7, 2, 12),
        declination: -7.817375675543936,
        horizontal: 30753.614541786785,
        uncertainty: 0.31404771583553437,
      ),
      (
        name: 'Cape Town',
        lat: -33.9,
        lon: 18.4,
        at: DateTime.utc(2028, 3, 15),
        declination: -27.098674967454507,
        horizontal: 10752.08697887615,
        uncertainty: 0.5669423940938548,
      ),
      (
        name: 'Reykjavik near end of validity',
        lat: 64.1,
        lon: -21.9,
        at: DateTime.utc(2029, 11, 30),
        declination: -10.083856930405362,
        horizontal: 13299.499273568994,
        uncertainty: 0.4832186557934666,
      ),
      (
        name: 'Buenos Aires',
        lat: -34.6,
        lon: -58.4,
        at: DateTime.utc(2027, 6),
        declination: -10.354710268226757,
        horizontal: 16851.326246314653,
        uncertainty: 0.41344345284337863,
      ),
    ];

    for (final c in cases) {
      test('${c.name} matches the reference', () {
        final result = model.estimate(
          latitude: c.lat,
          longitude: c.lon,
          at: c.at,
        );
        expect(result, isNotNull);
        expect(result!.degrees, closeTo(c.declination, 1e-4));
        expect(result.horizontalIntensityNanoTesla, closeTo(c.horizontal, 0.1));
        expect(result.uncertaintyDegrees, closeTo(c.uncertainty, 1e-4));
        expect(result.quality, ARDeclinationQuality.nominal);
        expect(result.isUsable, isTrue);
        expect(result.model, 'WMM-2025');
        expect(result.modelEpoch, 2025.0);
      });
    }
  });

  group('quality zones', () {
    test('high latitude is a caution zone and not usable', () {
      final result = model.estimate(
        latitude: 80,
        longitude: -100,
        at: DateTime.utc(2027, 7, 2, 12),
      )!;
      expect(result.degrees, closeTo(-23.281017694830695, 1e-4));
      expect(result.horizontalIntensityNanoTesla, closeTo(2216.2, 0.1));
      expect(result.quality, ARDeclinationQuality.caution);
      expect(result.isUsable, isFalse);
      expect(result.uncertaintyDegrees, closeTo(2.4580681419294694, 1e-3));
    });

    test('next to the magnetic pole is a blackout zone', () {
      final result = model.estimate(
        latitude: 85,
        longitude: 130,
        at: DateTime.utc(2026, 7),
      )!;
      expect(result.quality, ARDeclinationQuality.blackout);
      expect(result.isUsable, isFalse);
      expect(result.horizontalIntensityNanoTesla, lessThan(2000));
      expect(result.uncertaintyDegrees, greaterThan(10));
    });
  });

  group('fails closed', () {
    final inside = DateTime.utc(2026, 6);

    test('outside the five-year validity window', () {
      expect(
        model.estimate(
          latitude: 0,
          longitude: 0,
          at: DateTime.utc(2024, 12, 31, 23),
        ),
        isNull,
      );
      expect(
        model.estimate(latitude: 0, longitude: 0, at: DateTime.utc(2030)),
        isNull,
      );
      expect(ARMagneticDeclinationModel.isValidAt(inside), isTrue);
      expect(
        ARMagneticDeclinationModel.isValidAt(DateTime.utc(2031)),
        isFalse,
      );
    });

    test('invalid coordinates and altitude', () {
      expect(
        model.estimate(latitude: double.nan, longitude: 0, at: inside),
        isNull,
      );
      expect(
        model.estimate(latitude: 0, longitude: double.infinity, at: inside),
        isNull,
      );
      expect(
        model.estimate(latitude: 91, longitude: 0, at: inside),
        isNull,
      );
      expect(
        model.estimate(latitude: 0, longitude: 181, at: inside),
        isNull,
      );
      expect(
        model.estimate(
          latitude: 0,
          longitude: 0,
          at: inside,
          altitudeMeters: double.nan,
        ),
        isNull,
      );
    });

    test('at the geographic poles', () {
      expect(
        model.estimate(latitude: 90, longitude: 0, at: inside),
        isNull,
      );
      expect(
        model.estimate(latitude: -89.95, longitude: 0, at: inside),
        isNull,
      );
    });
  });

  group('time handling', () {
    test('decimal year is computed in UTC', () {
      expect(
        ARMagneticDeclinationModel.decimalYear(DateTime.utc(2026, 7, 2, 12)),
        closeTo(2026.5, 1e-9),
      );
      // The same instant expressed in another zone gives the same year.
      final local = DateTime.utc(2026, 7, 2, 12).toLocal();
      expect(
        ARMagneticDeclinationModel.decimalYear(local),
        closeTo(2026.5, 1e-9),
      );
    });

    test('secular variation changes the declination over time', () {
      final early = model.estimate(
        latitude: 35,
        longitude: 139,
        at: DateTime.utc(2025),
      )!;
      final later = model.estimate(
        latitude: 35,
        longitude: 139,
        at: DateTime.utc(2029, 12),
      )!;
      expect(early.degrees, isNot(closeTo(later.degrees, 0.05)));
    });
  });

  group('heading conversion', () {
    const east = ARMagneticDeclination(
      degrees: 15,
      horizontalIntensityNanoTesla: 19000,
      uncertaintyDegrees: 0.4,
      quality: ARDeclinationQuality.nominal,
      model: 'WMM-2025',
      modelEpoch: 2025,
      decimalYear: 2026,
    );
    const west = ARMagneticDeclination(
      degrees: -27,
      horizontalIntensityNanoTesla: 10000,
      uncertaintyDegrees: 0.5,
      quality: ARDeclinationQuality.nominal,
      model: 'WMM-2025',
      modelEpoch: 2025,
      decimalYear: 2026,
    );

    test('true = magnetic + declination, wrapped into [0, 360)', () {
      expect(east.toTrueHeading(10), closeTo(25, 1e-9));
      expect(east.toTrueHeading(350), closeTo(5, 1e-9));
      expect(west.toTrueHeading(10), closeTo(343, 1e-9));
      expect(west.toTrueHeading(270), closeTo(243, 1e-9));
    });

    test('conversion round trips', () {
      for (final heading in <double>[0, 1, 90, 179.5, 270, 359.9]) {
        expect(
          east.toMagneticHeading(east.toTrueHeading(heading)),
          closeTo(heading, 1e-9),
        );
        expect(
          west.toMagneticHeading(west.toTrueHeading(heading)),
          closeTo(heading, 1e-9),
        );
      }
    });

    test('normalizeHeadingDegrees', () {
      expect(normalizeHeadingDegrees(-10), closeTo(350, 1e-9));
      expect(normalizeHeadingDegrees(360), 0);
      expect(normalizeHeadingDegrees(725), closeTo(5, 1e-9));
      expect(normalizeHeadingDegrees(-1e-20), lessThan(360));
    });

    test('toMap carries provenance', () {
      final map = east.toMap();
      expect(map['model'], 'WMM-2025');
      expect(map['quality'], 'nominal');
      expect(map['degrees'], 15);
      expect(map['modelEpoch'], 2025);
    });
  });
}
