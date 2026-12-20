import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/widgets/continue_ar_trail_card.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/trail_presentation.dart';
import 'package:jejaku/features/trails/presentation/trail_progress_text.dart';
import 'package:jejaku/features/trails/widgets/active_ar_trail_banner.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

ARTrailProgress _progress({
  required String current,
  Set<String> completed = const {},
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

Widget _app(Widget child, String language) {
  return MaterialApp(
    locale: Locale(language),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: appSupportedLocales,
    home: Scaffold(body: child),
  );
}

ActiveARTrailBanner _banner(
  ARTrailProgress progress, {
  String? current = 'Clock tower',
  String? next = 'Market',
  String? leg = '40 m east',
}) {
  return ActiveARTrailBanner(
    progress: progress,
    onResume: () {},
    onDismiss: () {},
    onOpenRoute: () {},
    onFinish: () {},
    currentStopTitle: current,
    nextStopTitle: next,
    nextLegLabel: leg,
  );
}

void main() {
  group('ARTrailProgressText', () {
    testWidgets('English matches the model getters', (tester) async {
      late AppLocalizations l10n;
      await tester.pumpWidget(_app(
        Builder(builder: (context) {
          l10n = context.l10n;
          return const SizedBox.shrink();
        }),
        'en',
      ));
      for (final done in [
        <String>{},
        {'a'},
        {'a', 'b', 'c'},
        {'a', 'b', 'c', 'd'},
      ]) {
        final progress = _progress(current: 'b', completed: done);
        expect(progress.stopOfText(l10n), progress.currentStopLabel);
        expect(progress.reachedText(l10n), progress.progressLabel);
        expect(
          progress.stopsLeftText(l10n, whenComplete: 'done'),
          remainingStopCountLabel(progress, whenComplete: 'done'),
          reason: '${done.length} done',
        );
      }
    });
  });

  group('ActiveARTrailBanner', () {
    testWidgets('reads in English', (tester) async {
      await tester.pumpWidget(
        _app(_banner(_progress(current: 'b', completed: {'a'})), 'en'),
      );
      expect(find.text('Stop 2 of 4 - 1/4 reached'), findsOneWidget);
      expect(
        find.text('At Clock tower - next Market - 40 m east'),
        findsOneWidget,
      );
      expect(find.byTooltip('Resume trail'), findsOneWidget);
      expect(find.byTooltip('Dismiss trail'), findsOneWidget);
      expect(find.byTooltip('Trail route'), findsOneWidget);
      expect(find.byTooltip('Finish trail'), findsOneWidget);
    });

    testWidgets('reads in Indonesian', (tester) async {
      await tester.pumpWidget(
        _app(_banner(_progress(current: 'b', completed: {'a'})), 'id'),
      );
      expect(find.text('Perhentian 2 dari 4 - 1/4 tercapai'), findsOneWidget);
      expect(
        find.text('Di Clock tower - berikutnya Market - 40 m east'),
        findsOneWidget,
      );
      expect(find.byTooltip('Lanjutkan rute'), findsOneWidget);
      expect(find.byTooltip('Akhiri rute'), findsOneWidget);
      expect(find.byTooltip('Rincian rute'), findsOneWidget);
      expect(find.byTooltip('Selesaikan rute'), findsOneWidget);
    });

    testWidgets('the last stop counts what is left, then says ready',
        (tester) async {
      await tester.pumpWidget(
        _app(_banner(_progress(current: 'd', completed: {'a', 'd'})), 'en'),
      );
      expect(find.text('At Clock tower - 2 stops left'), findsOneWidget);

      await tester.pumpWidget(
        _app(
          _banner(_progress(current: 'd', completed: {'a', 'b', 'c', 'd'})),
          'id',
        ),
      );
      expect(find.text('Di Clock tower - siap diselesaikan'), findsOneWidget);

      await tester.pumpWidget(
        _app(_banner(_progress(current: 'd', completed: {'a', 'b', 'd'})), 'id'),
      );
      expect(find.text('Di Clock tower - sisa 1 perhentian'), findsOneWidget);
    });

    testWidgets('without a next stop or a leg it shortens the line',
        (tester) async {
      await tester.pumpWidget(
        _app(_banner(_progress(current: 'b'), next: null), 'en'),
      );
      expect(find.text('At Clock tower'), findsOneWidget);

      await tester.pumpWidget(
        _app(_banner(_progress(current: 'b'), leg: null), 'id'),
      );
      expect(find.text('Di Clock tower - berikutnya Market'), findsOneWidget);
    });

    testWidgets('shows no stop line without a current stop title',
        (tester) async {
      await tester.pumpWidget(
        _app(_banner(_progress(current: 'b'), current: null), 'en'),
      );
      expect(
        find.byKey(const ValueKey('active_ar_trail_stop_context')),
        findsNothing,
      );
    });
  });

  group('ContinueARTrailCard', () {
    testWidgets('keeps the English line the smoke test relies on',
        (tester) async {
      await tester.pumpWidget(_app(
        ContinueARTrailCard(
          progress: _progress(current: 'b', completed: {'a', 'b'}),
          currentStopTitle: 'Rooftop sunset',
          onResume: () {},
        ),
        'en',
      ));
      expect(find.text('Continue AR trail'), findsOneWidget);
      expect(find.text('Resume'), findsOneWidget);
      expect(
        find.text('Stop 2 of 4 - 2/4 reached - Rooftop sunset - 2 stops left'),
        findsOneWidget,
      );
    });

    testWidgets('reads in Indonesian and resumes on tap', (tester) async {
      var resumed = 0;
      await tester.pumpWidget(_app(
        ContinueARTrailCard(
          progress: _progress(
            current: 'd',
            completed: {'a', 'b', 'c', 'd'},
          ),
          currentStopTitle: 'Rooftop sunset',
          onResume: () => resumed++,
        ),
        'id',
      ));
      expect(find.text('Lanjutkan rute AR'), findsOneWidget);
      expect(
        find.text(
          'Perhentian 4 dari 4 - 4/4 tercapai - Rooftop sunset - siap diselesaikan',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Lanjutkan'));
      expect(resumed, 1);
    });
  });
}
