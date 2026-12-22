import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/active_trail_route_presentation.dart';
import 'package:jejaku/features/trails/presentation/trail_sheet_text.dart';
import 'package:jejaku/features/trails/widgets/active_trail_route_cues.dart';
import 'package:jejaku/features/trails/widgets/active_trail_route_sheet.dart';
import 'package:jejaku/features/trails/widgets/active_trail_route_tiles.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(String language, Widget child) {
  return MaterialApp(
    locale: Locale(language),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: appSupportedLocales,
    home: Scaffold(body: child),
  );
}

Future<AppLocalizations> _l10n(WidgetTester tester, String language) async {
  late AppLocalizations l10n;
  await tester.pumpWidget(
    _app(
      language,
      Builder(builder: (context) {
        l10n = context.l10n;
        return const SizedBox.shrink();
      }),
    ),
  );
  return l10n;
}

ARTrailRoutePoint _point(
  String id, {
  double? distance = 100,
  double? bearing = 45,
  double longitude = 0,
  bool isPrivate = false,
  bool review = false,
  bool wall = false,
}) {
  return ARTrailRoutePoint(
    memoryId: id,
    title: 'Stop ${id.toUpperCase()}',
    latitude: 0,
    longitude: longitude,
    distanceFromOriginMeters: distance,
    bearingFromOriginDegrees: bearing,
    isPrivate: isPrivate,
    needsCalibrationReview: review,
    isWallLinked: wall,
  );
}

ARTrailRoute _route(List<ARTrailRoutePoint> points) {
  return const ARTrailRouteService().routeFor(points: points);
}

ARTrailProgress _progress(Set<String> completed, {String current = 'b'}) {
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
  final plain = _route([
    _point('a'),
    _point('b', longitude: 0.003),
    _point('c', longitude: 0.006),
  ]);
  final mixed = _route([
    _point('a', wall: true, isPrivate: true),
    _point('b', longitude: 0.003, review: true, isPrivate: true, wall: true),
    _point('c', longitude: 0.006, review: true),
  ]);
  final reviewOnly = _route([_point('a', review: true), _point('b')]);
  final privateOnly = _route([_point('a', isPrivate: true), _point('b')]);

  testWidgets('English route text equals the model labels', (tester) async {
    final l10n = await _l10n(tester, 'en');
    for (final route in [plain, mixed, reviewOnly, privateOnly, _route([])]) {
      expect(route.effortText(l10n), route.routeEffortLabel);
      expect(route.headingText(l10n), route.routeHeadingLabel);
      expect(route.contextText(l10n), route.routeContextLabel);
      expect(route.advisoryText(l10n), route.advisoryLabel);
    }
    for (final leg in plain.legs) {
      expect(leg.nextStopText(l10n), leg.nextStopLabel);
    }
  });

  testWidgets('English stop and status text equals the presentation labels',
      (tester) async {
    final l10n = await _l10n(tester, 'en');
    for (final point in [
      _point('a'),
      _point('a', distance: null, bearing: null),
      _point('a', bearing: null),
      _point('a', wall: true, isPrivate: true, review: true),
      _point('a', distance: null, bearing: null, isPrivate: true),
    ]) {
      expect(stopContextText(l10n, point), stopContextLabel(point));
      expect(nextMissingStopText(l10n, point), nextMissingStopLabel(point));
    }
    for (final status in ActiveTrailStopStatus.values) {
      expect(status.actionText(l10n), status.actionLabel);
    }
    for (final status in ActiveTrailLegStatus.values) {
      expect(status.labelText(l10n), status.label);
    }
    final progress = _progress({'a'});
    expect(
      currentStopText(l10n, progress, plain),
      currentStopLabel(progress, plain),
    );
    final lost = _progress({'a'}, current: 'zzz');
    expect(currentStopText(l10n, lost, plain), currentStopLabel(lost, plain));
  });

  testWidgets('Indonesian route text', (tester) async {
    final l10n = await _l10n(tester, 'id');
    expect(plain.headingText(l10n), 'Rute NE ke NE');
    expect(mixed.contextText(l10n), endsWith(' - 2 perhentian dinding'));
    expect(mixed.advisoryText(l10n), '2 pribadi - 2 perlu ditinjau');
    expect(reviewOnly.advisoryText(l10n), '1 perlu ditinjau');
    expect(plain.advisoryText(l10n), 'Rute publik');
    expect(plain.legs.first.nextStopText(l10n), startsWith('Berikutnya Stop B - '));
    expect(plain.legs.first.toStopText(l10n), startsWith('Ke Stop B - '));
    expect(
      stopContextText(l10n, _point('a', wall: true, isPrivate: true)),
      '100 m NE - Perhentian dinding - Pribadi',
    );
    expect(
      stopContextText(l10n, _point('a', distance: null, bearing: null)),
      'Perhentian rute',
    );
    expect(
      nextMissingStopText(l10n, _point('a')),
      'Belum dicapai berikutnya: Stop A - 100 m NE',
    );
    expect(
      ActiveTrailStopStatus.missing.actionText(l10n),
      'Belum dicapai sebelum selesai - kembali',
    );
    expect(ActiveTrailLegStatus.gap.labelText(l10n), 'Celah perhentian terlewat');
    expect(
      currentStopText(l10n, _progress({'a'}), plain),
      'Saat ini Stop B',
    );
  });

  group('widgets', () {
    testWidgets('cues read in Indonesian', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        _app(
          'id',
          Column(
            children: [
              ActiveTrailIncompleteCue(
                point: _point('a'),
                remainingStopCount: 2,
                onSelectStop: () => tapped++,
              ),
              const ActiveTrailCompletionCue(stopCount: 3),
            ],
          ),
        ),
      );
      expect(find.text('Sisa 2 perhentian sebelum selesai'), findsOneWidget);
      expect(
        find.text('Belum dicapai berikutnya: Stop A - 100 m NE'),
        findsOneWidget,
      );
      expect(find.text('Semua 3 perhentian tercapai'), findsOneWidget);
      expect(find.text('Rute selesai - siap diselesaikan'), findsOneWidget);
      await tester.tap(find.text('Ke sana'));
      expect(tapped, 1);
    });

    testWidgets('cues keep their English text', (tester) async {
      await tester.pumpWidget(
        _app(
          'en',
          Column(
            children: [
              ActiveTrailIncompleteCue(
                point: _point('a'),
                remainingStopCount: 1,
                onSelectStop: () {},
              ),
              const ActiveTrailCompletionCue(stopCount: 3),
            ],
          ),
        ),
      );
      expect(find.text('1 stop left before finish'), findsOneWidget);
      expect(find.text('Next missing Stop A - 100 m NE'), findsOneWidget);
      expect(find.text('All 3 stops reached'), findsOneWidget);
      expect(find.text('Route complete - ready to finish'), findsOneWidget);
      expect(find.text('Go'), findsOneWidget);
    });

    testWidgets('stop and leg tiles read in Indonesian', (tester) async {
      await tester.pumpWidget(
        _app(
          'id',
          Column(
            children: [
              ActiveTrailRouteStopTile(
                point: _point('a', isPrivate: true),
                stopNumber: 1,
                status: ActiveTrailStopStatus.current,
                onTap: () {},
                onOpenDetails: () {},
              ),
              ActiveTrailRouteLegTile(
                leg: plain.legs.first,
                status: ActiveTrailLegStatus.upcoming,
              ),
            ],
          ),
        ),
      );
      expect(find.text('Perhentian 1 Stop A'), findsOneWidget);
      expect(find.text('Perhentian saat ini - lanjutkan di sini'), findsOneWidget);
      expect(find.text('100 m NE - Pribadi'), findsOneWidget);
      expect(find.byTooltip('Buka detail perhentian'), findsOneWidget);
      expect(find.text('Ruas berikutnya'), findsOneWidget);
      expect(find.textContaining('Ke Stop B - '), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('^Ruas Stop A ke Stop B - Ruas berikutnya')),
        findsWidgets,
      );
    });

    testWidgets('the sheet is fully Indonesian', (tester) async {
      await tester.pumpWidget(
        _app(
          'id',
          ActiveTrailRouteSheet(
            progress: _progress({'a', 'b'}, current: 'c'),
            route: mixed,
            onResume: () {},
            onSelectStop: (_) {},
            onOpenStopDetails: (_) {},
            onDismiss: () {},
            onFinish: () {},
          ),
        ),
      );
      expect(find.text('Rute aktif'), findsOneWidget);
      expect(find.text('2/3 tercapai'), findsOneWidget);
      expect(find.text('sisa 1 perhentian'), findsWidgets);
      expect(find.text('2 pribadi - 2 perlu ditinjau'), findsOneWidget);
      expect(find.text('Saat ini Stop C'), findsOneWidget);
      expect(find.text('Perhentian 1 Stop A'), findsOneWidget);
      expect(find.text('Sisa 1 perhentian sebelum selesai'), findsOneWidget);
      // None of the old English chips or labels remain.
      expect(find.textContaining('remaining'), findsNothing);
      expect(find.textContaining('Current'), findsNothing);
      expect(find.textContaining('left before'), findsNothing);
    });
  });
}
