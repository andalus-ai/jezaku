import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_vertical_placement_hint.dart';
import 'package:jejaku/l10n/app_localizations_en.dart';
import 'package:jejaku/l10n/app_localizations_id.dart';

void main() {
  const policy = ARVerticalPlacementPolicy();
  final en = AppLocalizationsEn();
  final id = AppLocalizationsId();

  ARVerticalPlacement resolve({
    double anchor = 710,
    double? anchorAccuracy,
    double? viewerAccuracy,
  }) {
    return policy.resolve(
      anchorAltitudeMeters: anchor,
      anchorAccuracyMeters: anchorAccuracy,
      viewerAltitudeMeters: 700,
      viewerAccuracyMeters: viewerAccuracy,
    );
  }

  group('arVerticalPlacementHint', () {
    test('says nothing without a placement', () {
      expect(arVerticalPlacementHint(en, null), isNull);
    });

    test('says nothing for a trusted height', () {
      final trusted = resolve(anchorAccuracy: 1, viewerAccuracy: 1);

      expect(trusted.quality, ARVerticalPlacementQuality.trusted);
      expect(arVerticalPlacementHint(en, trusted), isNull);
    });

    test('names the likely error of a rough height, in whole metres', () {
      // Combined error sqrt(5^2 + 5^2) = 7.07 m.
      final rough = resolve(anchorAccuracy: 5, viewerAccuracy: 5);

      expect(rough.quality, ARVerticalPlacementQuality.rough);
      expect(
        arVerticalPlacementHint(en, rough),
        'Height is approximate (about ±7 m).',
      );
      expect(
        arVerticalPlacementHint(id, rough),
        'Ketinggian hanya perkiraan (sekitar ±7 m).',
      );
    });

    test('an unreported accuracy is shown with the assumed error', () {
      expect(
        arVerticalPlacementHint(en, resolve()),
        'Height is approximate (about ±14 m).',
      );
    });

    test('an unknown height says it is shown at the viewer level', () {
      final unknown = resolve(anchor: 0);

      expect(
        arVerticalPlacementHint(en, unknown),
        'This frame has no recorded height, so it is shown at your level.',
      );
      expect(
        arVerticalPlacementHint(id, unknown),
        'Frame ini tidak punya data ketinggian, jadi ditampilkan setara '
        'posisimu.',
      );
    });
  });
}
