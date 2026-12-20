import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_map_point.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/widgets/home_map_panels.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

AnchorMapPoint _point({double meters = 12}) {
  return AnchorMapPoint(
    memory: AnchorMemory(
      id: 'm1',
      title: 'Old town frame',
      caption: '',
      distanceLabel: '12 m',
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
        anchorType: 'Hybrid geo/orientation',
        captureSource: 'GPS + compass + gyro',
      ),
    ),
    distanceMeters: meters,
    bearingDegrees: 45,
    directionLabel: 'NE',
    radiusFraction: 0.3,
    eastFraction: 0.2,
    northFraction: 0.2,
  );
}

Widget _app(Widget child, String language) {
  return MaterialApp(
    locale: Locale(language),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: appSupportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  group('HomeMapContextPanel', () {
    Widget panel({int anchors = 3, int walls = 2, int stops = 3}) {
      return HomeMapContextPanel(
        anchorCount: anchors,
        radiusMeters: 100,
        nearestPoint: _point(),
        wallLinkedCount: walls,
        trailStopCount: stops,
        trailSummaryLabel: null,
      );
    }

    testWidgets('reads in English', (tester) async {
      await tester.pumpWidget(_app(panel(), 'en'));

      expect(find.text('100 m perimeter'), findsOneWidget);
      expect(find.text('3 anchors mapped'), findsOneWidget);
      expect(find.text('2 with walls'), findsOneWidget);
      expect(find.text('Nearest 12 m NE'), findsOneWidget);
      expect(find.text('Trail 3 stops'), findsOneWidget);
    });

    testWidgets('one anchor is singular', (tester) async {
      await tester.pumpWidget(_app(panel(anchors: 1), 'en'));

      expect(find.text('1 anchor mapped'), findsOneWidget);
    });

    testWidgets('reads in Indonesian', (tester) async {
      await tester.pumpWidget(_app(panel(), 'id'));

      expect(find.text('Radius 100 m'), findsOneWidget);
      expect(find.text('3 jangkar dipetakan'), findsOneWidget);
      expect(find.text('2 dengan dinding'), findsOneWidget);
      expect(find.text('Terdekat 12 m NE'), findsOneWidget);
      expect(find.text('Rute 3 perhentian'), findsOneWidget);
      expect(find.textContaining('perimeter'), findsNothing);
    });
  });

  group('HomeMapActionBar', () {
    Widget bar() => HomeMapActionBar(
          canStartTrail: true,
          canStartArTrail: true,
          onStartTrail: () {},
          onStartArTrail: () {},
          onOpenArView: () {},
        );

    testWidgets('buttons read in English', (tester) async {
      await tester.pumpWidget(_app(bar(), 'en'));

      expect(find.text('Start trail'), findsOneWidget);
      expect(find.text('AR trail'), findsOneWidget);
      expect(find.text('AR View'), findsOneWidget);
    });

    testWidgets('buttons read in Indonesian', (tester) async {
      await tester.pumpWidget(_app(bar(), 'id'));

      expect(find.text('Mulai rute'), findsOneWidget);
      expect(find.text('Rute AR'), findsOneWidget);
      expect(find.text('Tampilan AR'), findsOneWidget);
    });
  });

  group('map markers', () {
    testWidgets('the viewer dot has a tooltip in the app language',
        (tester) async {
      await tester.pumpWidget(
        _app(
          const Stack(children: [HomeViewerPositionDot(size: Size(200, 200))]),
          'id',
        ),
      );

      expect(find.byTooltip('Posisimu'), findsOneWidget);
    });

    testWidgets('a pin is named for screen readers in both languages',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(HomeMapPin(point: _point(), onTap: () {}), 'en'),
      );
      expect(
        find.bySemanticsLabel(RegExp('Open Old town frame, 12 m NE')),
        findsOneWidget,
      );

      await tester.pumpWidget(
        _app(HomeMapPin(point: _point(), onTap: () {}), 'id'),
      );
      await tester.pump();
      expect(
        find.bySemanticsLabel(RegExp('Buka Old town frame, 12 m NE')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });
}
