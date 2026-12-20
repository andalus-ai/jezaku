import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/active_trail_route_presentation.dart';
import 'package:jejaku/features/trails/presentation/trail_route_text.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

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

ARTrailRoutePoint _point(
  String id, {
  double? distance,
  double? bearing,
  double latitude = 0,
  double longitude = 0,
}) {
  return ARTrailRoutePoint(
    memoryId: id,
    title: 'Stop ${id.toUpperCase()}',
    latitude: latitude,
    longitude: longitude,
    distanceFromOriginMeters: distance,
    bearingFromOriginDegrees: bearing,
  );
}

ARTrailProgress _progress({
  required String current,
  required Set<String> completed,
}) {
  return ARTrailProgress(
    session: ARTrailSession.fromMemoryIds(
      title: 'Old town',
      memoryIds: const ['a', 'b', 'c'],
    ),
    currentMemoryId: current,
    completedMemoryIds: completed,
    startedAt: DateTime.utc(2026, 12, 6, 9),
  );
}

void main() {
  const distances = <double>[0, 12, 12.4, 79.9, 80, 81, 949, 950, 1234, 9499, 9500, 24000];

  testWidgets('English distance and walk time match the model formatters',
      (tester) async {
    final l10n = await _l10n(tester, 'en');
    for (final meters in distances) {
      expect(
        trailRouteDistanceText(l10n, meters),
        formatARTrailRouteDistance(meters),
        reason: '$meters route',
      );
      expect(
        trailPointDistanceText(l10n, meters),
        formatARTrailPointDistance(meters),
        reason: '$meters point',
      );
      expect(
        trailWalkTimeText(l10n, meters),
        formatARTrailWalkTime(meters),
        reason: '$meters walk',
      );
    }
  });

  testWidgets('Indonesian uses a decimal comma and its own words',
      (tester) async {
    final l10n = await _l10n(tester, 'id');
    expect(trailPointDistanceText(l10n, 12), '12 m');
    expect(trailPointDistanceText(l10n, 12.4), '12,4 m');
    expect(trailRouteDistanceText(l10n, 1234), '1,2 km');
    expect(trailWalkTimeText(l10n, 40), '<1 mnt jalan');
    expect(trailWalkTimeText(l10n, 400), '5 mnt jalan');
  });

  group('remaining text', () {
    final route = const ARTrailRouteService().routeFor(
      points: [
        _point('a', distance: 100, latitude: 0, longitude: 0),
        _point('b', distance: 200, latitude: 0, longitude: 0.003),
        _point('c', distance: 300, latitude: 0, longitude: 0.006),
      ],
    );

    testWidgets('English matches trailProgressRemainingLabel', (tester) async {
      final l10n = await _l10n(tester, 'en');
      final states = [
        _progress(current: 'a', completed: {'a'}),
        _progress(current: 'b', completed: {'a', 'b'}),
        _progress(current: 'c', completed: {'a'}),
        _progress(current: 'c', completed: {'a', 'b', 'c'}),
      ];
      for (final progress in states) {
        expect(
          trailProgressRemainingText(l10n, progress, route),
          trailProgressRemainingLabel(progress, route),
          reason: '${progress.currentMemoryId} ${progress.completedStopCount}',
        );
      }
      expect(
        trailRemainingEffortText(l10n, route, 'c'),
        route.remainingEffortLabelFrom('c'),
      );
    });

    testWidgets('Indonesian wording', (tester) async {
      final l10n = await _l10n(tester, 'id');
      expect(
        trailProgressRemainingText(
          l10n,
          _progress(current: 'c', completed: {'a'}),
          route,
        ),
        'sisa 2 perhentian',
      );
      expect(
        trailProgressRemainingText(
          l10n,
          _progress(current: 'c', completed: {'a', 'b', 'c'}),
          route,
        ),
        'Rute selesai',
      );
      expect(
        trailProgressRemainingText(
          l10n,
          _progress(current: 'a', completed: {'a'}),
          route,
        ),
        startsWith('Sisa '),
      );
      expect(
        trailProgressRemainingText(
          l10n,
          _progress(current: 'a', completed: {'a'}),
          route,
        ),
        endsWith('mnt jalan'),
      );
    });
  });

  group('missing stop text', () {
    testWidgets('English matches missingRoutePointLabel', (tester) async {
      final l10n = await _l10n(tester, 'en');
      for (final point in [
        _point('a'),
        _point('a', distance: 120),
        _point('a', distance: 120, bearing: 45),
        _point('a', distance: 12.5, bearing: 270),
      ]) {
        expect(
          missingRoutePointText(l10n, point),
          missingRoutePointLabel(point),
        );
      }
    });

    testWidgets('Indonesian wording', (tester) async {
      final l10n = await _l10n(tester, 'id');
      expect(
        missingRoutePointText(l10n, _point('a')),
        'Belum dicapai: Stop A',
      );
      expect(
        missingRoutePointText(l10n, _point('a', distance: 12.5, bearing: 45)),
        'Belum dicapai: Stop A - 12,5 m NE',
      );
    });
  });
}
