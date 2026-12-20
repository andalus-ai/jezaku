import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/widgets/active_trail_end_dialog.dart';
import 'package:jejaku/features/trails/widgets/active_trail_route_sheet.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

ARTrailProgress _progress({
  required String current,
  required Set<String> completed,
}) {
  return ARTrailProgress(
    session: ARTrailSession.fromMemoryIds(
      title: 'Old town',
      memoryIds: const ['a', 'b', 'c', 'd'],
    ),
    currentMemoryId: current,
    completedMemoryIds: completed,
    startedAt: DateTime.utc(2026, 12, 6, 9),
  );
}

Widget _app(String language, Widget Function(BuildContext) body) {
  return MaterialApp(
    locale: Locale(language),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: appSupportedLocales,
    home: Scaffold(body: Builder(builder: body)),
  );
}

Future<void> _openDialog(
  WidgetTester tester, {
  required String language,
  required ARTrailProgress progress,
  required bool canFinish,
  required void Function(ActiveTrailEndDecision?) onDecision,
}) async {
  await tester.pumpWidget(
    _app(
      language,
      (context) => TextButton(
        onPressed: () async {
          onDecision(
            await showActiveTrailEndDialog(
              context: context,
              progress: progress,
              canFinish: canFinish,
            ),
          );
        },
        child: const Text('open'),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  group('showActiveTrailEndDialog', () {
    testWidgets('warns about an unfinished trail in English', (tester) async {
      await _openDialog(
        tester,
        language: 'en',
        progress: _progress(current: 'b', completed: {'a', 'b'}),
        canFinish: false,
        onDecision: (_) {},
      );
      expect(find.text('End active trail?'), findsOneWidget);
      expect(
        find.text(
          'This will remove progress for "Old town" at Stop 2 of 4 '
          '(2/4 reached). Completed and saved trails stay in your library.',
        ),
        findsOneWidget,
      );
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('End trail'), findsOneWidget);
      expect(find.text('Finish trail'), findsNothing);
    });

    testWidgets('warns about an unfinished trail in Indonesian',
        (tester) async {
      await _openDialog(
        tester,
        language: 'id',
        progress: _progress(current: 'b', completed: {'a', 'b'}),
        canFinish: false,
        onDecision: (_) {},
      );
      expect(find.text('Akhiri rute aktif?'), findsOneWidget);
      expect(
        find.text(
          'Ini akan menghapus progres "Old town" di Perhentian 2 dari 4 '
          '(2/4 tercapai). Rute yang sudah selesai dan tersimpan tetap ada '
          'di pustakamu.',
        ),
        findsOneWidget,
      );
      expect(find.text('Batal'), findsOneWidget);
      expect(find.text('Akhiri rute'), findsOneWidget);
    });

    testWidgets('offers finish or end without credit once complete',
        (tester) async {
      ActiveTrailEndDecision? decision;
      await _openDialog(
        tester,
        language: 'id',
        progress: _progress(current: 'd', completed: {'a', 'b', 'c', 'd'}),
        canFinish: true,
        onDecision: (value) => decision = value,
      );
      expect(find.text('Akhiri tanpa kredit'), findsOneWidget);
      expect(find.text('Selesaikan rute'), findsOneWidget);
      expect(find.textContaining('sudah selesai'), findsOneWidget);

      await tester.tap(find.text('Selesaikan rute'));
      await tester.pumpAndSettle();
      expect(decision, ActiveTrailEndDecision.finish);
    });

    testWidgets('cancel and end report their decisions', (tester) async {
      ActiveTrailEndDecision? decision;
      await _openDialog(
        tester,
        language: 'id',
        progress: _progress(current: 'a', completed: {'a'}),
        canFinish: false,
        onDecision: (value) => decision = value,
      );
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(decision, ActiveTrailEndDecision.cancel);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Akhiri rute'));
      await tester.pumpAndSettle();
      expect(decision, ActiveTrailEndDecision.end);
    });
  });

  group('ActiveTrailRouteSheet', () {
    ARTrailRoute route() {
      return const ARTrailRouteService().routeFor(
        points: [
          for (final id in ['a', 'b', 'c', 'd'])
            ARTrailRoutePoint(
              memoryId: id,
              title: 'Stop ${id.toUpperCase()}',
              latitude: 0,
              longitude: 0,
              distanceFromOriginMeters: 10,
              bearingFromOriginDegrees: 0,
              isPrivate: false,
              needsCalibrationReview: false,
              isWallLinked: false,
            ),
        ],
      );
    }

    Widget sheet(String language, {bool canFinish = true}) {
      return _app(
        language,
        (context) => ActiveTrailRouteSheet(
          progress: _progress(current: 'b', completed: {'a', 'b'}),
          route: route(),
          onResume: () {},
          onSelectStop: (_) {},
          onOpenStopDetails: (_) {},
          onDismiss: () {},
          onFinish: canFinish ? () {} : null,
        ),
      );
    }

    testWidgets('reads in English', (tester) async {
      await tester.pumpWidget(sheet('en'));
      expect(find.text('Active trail route'), findsOneWidget);
      expect(find.text('2/4 reached'), findsOneWidget);
      expect(find.text('Dismiss'), findsOneWidget);
      expect(find.text('Finish'), findsOneWidget);
      expect(find.text('Resume'), findsOneWidget);
    });

    testWidgets('reads in Indonesian', (tester) async {
      await tester.pumpWidget(sheet('id'));
      expect(find.text('Rute aktif'), findsOneWidget);
      expect(find.text('2/4 tercapai'), findsOneWidget);
      expect(find.text('Tutup'), findsOneWidget);
      expect(find.text('Selesaikan'), findsOneWidget);
      expect(find.text('Lanjutkan'), findsOneWidget);
    });

    testWidgets('hides Finish when the trail cannot be finished',
        (tester) async {
      await tester.pumpWidget(sheet('id', canFinish: false));
      expect(find.text('Selesaikan'), findsNothing);
    });
  });
}
