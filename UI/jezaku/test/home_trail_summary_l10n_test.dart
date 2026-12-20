import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_journey_step.dart';
import 'package:jejaku/features/home/models/anchor_map_point.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/presentation/anchor_journey_text.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

AnchorMemory _memory(String id) {
  return AnchorMemory(
    id: id,
    title: 'Frame $id',
    caption: '',
    distanceLabel: '5 m',
    capturedAgo: 'Just now',
    locationLabel: '-6.9, 107.6',
    latitude: -6.9,
    longitude: 107.6,
    reactions: 0,
    captureMetadata: const AnchorCaptureMetadata(
      altitudeMeters: 700,
      headingDegrees: 90,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: 3,
      anchorType: 'geospatial',
      captureSource: 'test',
    ),
  );
}

AnchorJourneyStep _step(double remaining) {
  return AnchorJourneyStep(
    point: AnchorMapPoint(
      memory: _memory('a'),
      distanceMeters: 12,
      bearingDegrees: 0,
      directionLabel: 'N',
      radiusFraction: 0.5,
      eastFraction: 0,
      northFraction: 0.5,
    ),
    index: 0,
    total: 3,
    previousMemory: null,
    nextMemory: _memory('b'),
    nextLegDistanceMeters: 40,
    nextLegBearingDegrees: 90,
    nextLegDirectionLabel: 'E',
    remainingDistanceMeters: remaining,
  );
}

Future<AppLocalizations> _l10n(WidgetTester tester, String language) async {
  late AppLocalizations l10n;
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(language),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: appSupportedLocales,
      home: Builder(builder: (context) {
        l10n = context.l10n;
        return const SizedBox.shrink();
      }),
    ),
  );
  return l10n;
}

void main() {
  const distances = <double>[
    0,
    -5,
    1,
    79,
    80,
    81,
    249.6,
    949,
    950,
    1234,
    9499,
    9500,
    24000,
  ];

  testWidgets('English text matches the model label for every distance',
      (tester) async {
    final l10n = await _l10n(tester, 'en');
    for (final meters in distances) {
      final step = _step(meters);
      expect(
        step.remainingRouteText(l10n),
        step.remainingRouteLabel,
        reason: '$meters m',
      );
    }
  });

  testWidgets('reads known English examples', (tester) async {
    final l10n = await _l10n(tester, 'en');
    expect(_step(0).remainingRouteText(l10n), 'No distance left');
    expect(_step(40).remainingRouteText(l10n), '40 m left - <1 min left');
    expect(_step(400).remainingRouteText(l10n), '400 m left - 5 min left');
    expect(_step(1234).remainingRouteText(l10n), '1.2 km left - 16 min left');
  });

  testWidgets('reads in Indonesian with a decimal comma', (tester) async {
    final l10n = await _l10n(tester, 'id');
    expect(_step(0).remainingRouteText(l10n), 'Tidak ada jarak tersisa');
    expect(_step(40).remainingRouteText(l10n), 'Sisa 40 m - <1 mnt lagi');
    expect(_step(400).remainingRouteText(l10n), 'Sisa 400 m - 5 mnt lagi');
    expect(_step(1234).remainingRouteText(l10n), 'Sisa 1,2 km - 16 mnt lagi');
    expect(_step(24000).remainingRouteText(l10n), 'Sisa 24 km - 300 mnt lagi');
  });

  test('remainingWalkMinutes rounds up and is 0 under a minute', () {
    expect(_step(79).remainingWalkMinutes, 0);
    expect(_step(80).remainingWalkMinutes, 1);
    expect(_step(81).remainingWalkMinutes, 2);
  });
}
