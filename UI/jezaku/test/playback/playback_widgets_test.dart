import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/widgets/playback_controls.dart';
import 'package:jejaku/features/playback/widgets/playback_poster.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_playback_controller.dart';

Widget _host(Widget child, {Locale? locale}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: appSupportedLocales,
    home: Scaffold(
      body: Center(child: SizedBox(width: 400, child: child)),
    ),
  );
}

const _tenSeconds = Duration(seconds: 10);

PlaybackState _state(
  PlaybackPhase phase, {
  Duration position = Duration.zero,
  Duration duration = _tenSeconds,
}) {
  return PlaybackState(phase: phase, position: position, duration: duration);
}

void main() {
  group('PlaybackControls', () {
    testWidgets('play starts the player and the button turns into pause',
        (tester) async {
      final controller = FakePlaybackController(_state(PlaybackPhase.ready));
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(PlaybackControls(controller: controller)));

      await tester.tap(find.byTooltip('Play'));
      await tester.pump();

      expect(controller.calls, ['play']);
      expect(find.byTooltip('Pause'), findsOneWidget);

      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();

      expect(controller.calls, ['play', 'pause']);
      expect(find.byTooltip('Play'), findsOneWidget);
    });

    testWidgets('an ended video offers replay', (tester) async {
      final controller = FakePlaybackController(
        _state(PlaybackPhase.ended, position: _tenSeconds),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(PlaybackControls(controller: controller)));

      await tester.tap(find.byTooltip('Replay'));
      await tester.pump();

      expect(controller.calls, ['play']);
      expect(controller.value.position, Duration.zero);
    });

    testWidgets('while opening, play is disabled and the spinner is named',
        (tester) async {
      final handle = tester.ensureSemantics();
      final controller = FakePlaybackController(
        const PlaybackState(phase: PlaybackPhase.loading),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(PlaybackControls(controller: controller)));

      expect(
        tester.widget<IconButton>(find.byType(IconButton)).onPressed,
        isNull,
      );
      expect(find.bySemanticsLabel('Loading video'), findsOneWidget);
      expect(find.byType(Slider), findsNothing);
      handle.dispose();
    });

    testWidgets('buffering keeps pause available and names the spinner',
        (tester) async {
      final handle = tester.ensureSemantics();
      final controller =
          FakePlaybackController(_state(PlaybackPhase.buffering));
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(PlaybackControls(controller: controller)));

      expect(find.byTooltip('Pause'), findsOneWidget);
      expect(find.bySemanticsLabel('Buffering'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('shows elapsed and total time and a seek bar', (tester) async {
      final controller = FakePlaybackController(
        _state(PlaybackPhase.paused, position: const Duration(seconds: 5)),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(PlaybackControls(controller: controller)));

      expect(find.text('0:05 / 0:10'), findsOneWidget);
      expect(tester.widget<Slider>(find.byType(Slider)).value, 0.5);
    });

    testWidgets('the seek bar speaks the position', (tester) async {
      final controller = FakePlaybackController(
        _state(PlaybackPhase.paused, position: const Duration(seconds: 5)),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(PlaybackControls(controller: controller)));

      final slider = tester.widget<Slider>(find.byType(Slider));

      expect(slider.semanticFormatterCallback!(0.5), '0:05 of 0:10');
    });

    testWidgets('dragging the seek bar seeks once, on release',
        (tester) async {
      final controller = FakePlaybackController(_state(PlaybackPhase.paused));
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(PlaybackControls(controller: controller)));

      await tester.drag(find.byType(Slider), const Offset(150, 0));
      await tester.pump();

      final seeks = controller.calls.where((c) => c.startsWith('seekTo'));
      expect(seeks, hasLength(1));
      expect(controller.value.position, greaterThan(Duration.zero));
    });

    testWidgets('no seek bar and no time when the length is unknown',
        (tester) async {
      final controller = FakePlaybackController(
        _state(PlaybackPhase.ready, duration: Duration.zero),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(PlaybackControls(controller: controller)));

      expect(find.byType(Slider), findsNothing);
      expect(find.textContaining('/'), findsNothing);
    });

    testWidgets('the play button is at least 48 by 48', (tester) async {
      final controller = FakePlaybackController(_state(PlaybackPhase.ready));
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(PlaybackControls(controller: controller)));

      final size = tester.getSize(find.byType(IconButton));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('follows the controller when its state changes',
        (tester) async {
      final controller = FakePlaybackController(_state(PlaybackPhase.ready));
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(PlaybackControls(controller: controller)));

      controller.emit(
        _state(PlaybackPhase.playing, position: const Duration(seconds: 2)),
      );
      await tester.pump();

      expect(find.byTooltip('Pause'), findsOneWidget);
      expect(find.text('0:02 / 0:10'), findsOneWidget);
    });

    testWidgets('a network failure explains and offers to try again',
        (tester) async {
      final controller = FakePlaybackController(
        const PlaybackState.failed(PlaybackFailure.networkFailed),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(PlaybackControls(controller: controller)));

      expect(
        find.text('Could not load the video. Check your connection and try '
            'again.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Try again'));
      await tester.pump();

      expect(controller.calls, ['retry']);
      expect(controller.value.phase, PlaybackPhase.loading);
    });

    testWidgets('failures a retry cannot fix show no retry button',
        (tester) async {
      for (final failure in [
        PlaybackFailure.missingFile,
        PlaybackFailure.unsupportedFormat,
        PlaybackFailure.notApproved,
      ]) {
        final controller = FakePlaybackController(PlaybackState.failed(failure));
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _host(PlaybackControls(controller: controller)),
        );

        expect(find.text('Try again'), findsNothing, reason: '$failure');
        expect(find.byType(IconButton), findsNothing, reason: '$failure');
      }
    });

    testWidgets('an unsupported device says so', (tester) async {
      final controller = FakePlaybackController(
        const PlaybackState(phase: PlaybackPhase.unsupported),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(PlaybackControls(controller: controller)));

      expect(
        find.text('Video playback is not available on this device.'),
        findsOneWidget,
      );
    });

    testWidgets('speaks Indonesian', (tester) async {
      final controller = FakePlaybackController(_state(PlaybackPhase.ready));
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          PlaybackControls(controller: controller),
          locale: const Locale('id'),
        ),
      );

      expect(find.byTooltip('Putar'), findsOneWidget);

      controller.emit(
        const PlaybackState.failed(PlaybackFailure.missingFile),
      );
      await tester.pump();

      expect(
        find.text('Berkas video ini tidak ada di perangkat Anda.'),
        findsOneWidget,
      );
    });
  });

  group('PlaybackPoster', () {
    testWidgets('shows the poster and starts playback on tap', (tester) async {
      var played = 0;
      await tester.pumpWidget(
        _host(
          PlaybackPoster(
            onPlay: () => played++,
            child: const SizedBox(height: 120, child: Text('poster')),
          ),
        ),
      );

      expect(find.text('poster'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.play_arrow_rounded));

      expect(played, 1);
    });

    testWidgets('is one named button for a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          PlaybackPoster(
            onPlay: () {},
            child: const SizedBox(height: 120),
          ),
        ),
      );

      expect(find.bySemanticsLabel('Play video'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('accepts a custom label and speaks Indonesian by default',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          PlaybackPoster(
            onPlay: () {},
            semanticLabel: 'Play Ana\'s recording',
            child: const SizedBox(height: 120),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Play Ana\'s recording'), findsOneWidget);

      await tester.pumpWidget(
        _host(
          PlaybackPoster(onPlay: () {}, child: const SizedBox(height: 120)),
          locale: const Locale('id'),
        ),
      );
      await tester.pump();
      expect(find.bySemanticsLabel('Putar video'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the tap target covers the whole poster', (tester) async {
      await tester.pumpWidget(
        _host(
          PlaybackPoster(
            onPlay: () {},
            child: const SizedBox(height: 120),
          ),
        ),
      );

      final inkWell = tester.getSize(find.byType(InkWell));
      final poster = tester.getSize(find.byType(PlaybackPoster));
      expect(inkWell, poster);
      expect(
        tester.getSize(find.byIcon(Icons.play_arrow_rounded)).shortestSide,
        greaterThan(0),
      );
    });
  });
}
