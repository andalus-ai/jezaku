import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/services/playback_budget.dart';
import 'package:jejaku/features/playback/services/video_playback_controller.dart';
import 'package:jejaku/features/playback/services/video_player_port.dart';

import 'support/fake_video_player_port.dart';

const _path = '/clips/a.mp4';

class _Rig {
  _Rig({
    Map<String, List<int>>? files,
    Object? initializeError,
    PlaybackBudget? budget,
    String slotId = 'a',
    void Function(String)? onPreempted,
  }) : probe = FakeVideoFileProbe(files ?? {_path: mp4Head}) {
    controller = VideoPlaybackController(
      path: _path,
      probe: probe,
      budget: budget,
      slotId: slotId,
      onPreempted: onPreempted,
      createPort: (path) {
        final port = FakeVideoPlayerPort(initializeError: initializeError);
        ports.add(port);
        return port;
      },
    );
  }

  final FakeVideoFileProbe probe;
  final List<FakeVideoPlayerPort> ports = [];
  late final VideoPlaybackController controller;

  FakeVideoPlayerPort get port => ports.last;
}

void main() {
  group('playbackStateFromPort', () {
    const open = VideoPortValue(
      isInitialized: true,
      duration: Duration(seconds: 10),
    );

    test('not yet initialised is loading', () {
      expect(
        playbackStateFromPort(const VideoPortValue(), started: false).phase,
        PlaybackPhase.loading,
      );
    });

    test('an error is a decode failure', () {
      final state = playbackStateFromPort(
        const VideoPortValue(isInitialized: true, hasError: true),
        started: true,
      );

      expect(state, const PlaybackState.failed(PlaybackFailure.decodeFailed));
    });

    test('opened but never played is ready, then paused once started', () {
      expect(playbackStateFromPort(open, started: false).phase,
          PlaybackPhase.ready);
      expect(playbackStateFromPort(open, started: true).phase,
          PlaybackPhase.paused);
    });

    test('playing and buffering', () {
      const playing = VideoPortValue(
        isInitialized: true,
        isPlaying: true,
        duration: Duration(seconds: 10),
        position: Duration(seconds: 3),
      );

      final state = playbackStateFromPort(playing, started: true);
      expect(state.phase, PlaybackPhase.playing);
      expect(state.position, const Duration(seconds: 3));
      expect(state.duration, const Duration(seconds: 10));

      const buffering = VideoPortValue(
        isInitialized: true,
        isPlaying: true,
        isBuffering: true,
      );
      expect(playbackStateFromPort(buffering, started: true).phase,
          PlaybackPhase.buffering);
    });

    test('completed reads as ended at the full length', () {
      const done = VideoPortValue(
        isInitialized: true,
        isCompleted: true,
        duration: Duration(seconds: 10),
        position: Duration(seconds: 9),
      );

      final state = playbackStateFromPort(done, started: true);

      expect(state.phase, PlaybackPhase.ended);
      expect(state.position, const Duration(seconds: 10));
    });

    test('a position past the end is clamped', () {
      const over = VideoPortValue(
        isInitialized: true,
        isPlaying: true,
        duration: Duration(seconds: 10),
        position: Duration(seconds: 12),
      );

      expect(
        playbackStateFromPort(over, started: true).position,
        const Duration(seconds: 10),
      );
    });
  });

  group('VideoPlaybackController', () {
    test('opens nothing until asked', () {
      final rig = _Rig();

      expect(rig.ports, isEmpty);
      expect(rig.controller.value.phase, PlaybackPhase.idle);
      expect(rig.controller.hasView, isFalse);
    });

    test('load checks the file, opens the decoder and becomes ready',
        () async {
      final rig = _Rig();

      await rig.controller.load();

      expect(rig.ports, hasLength(1));
      expect(rig.port.calls, ['initialize']);
      expect(rig.controller.value.phase, PlaybackPhase.ready);
      expect(rig.controller.value.duration, const Duration(seconds: 10));
      expect(rig.controller.hasView, isTrue);
    });

    test('loading twice opens one decoder', () async {
      final rig = _Rig();

      await Future.wait([rig.controller.load(), rig.controller.load()]);
      await rig.controller.load();

      expect(rig.ports, hasLength(1));
    });

    test('a missing file fails without touching the decoder', () async {
      final rig = _Rig(files: {});

      await rig.controller.play();

      expect(rig.ports, isEmpty);
      expect(
        rig.controller.value,
        const PlaybackState.failed(PlaybackFailure.missingFile),
      );
    });

    test('a file that is not a video fails as an unsupported format',
        () async {
      final rig = _Rig(files: {_path: List.filled(32, 7)});

      await rig.controller.play();

      expect(rig.ports, isEmpty);
      expect(rig.controller.value.failure, PlaybackFailure.unsupportedFormat);
    });

    test('a decoder that cannot open the file fails and is released',
        () async {
      final rig = _Rig(initializeError: StateError('no codec'));

      await rig.controller.play();

      expect(rig.controller.value.failure, PlaybackFailure.unsupportedFormat);
      expect(rig.port.disposed, isTrue);
      expect(rig.port.calls, isNot(contains('play')));
    });

    test('play opens, starts and reports playing', () async {
      final rig = _Rig();

      await rig.controller.play();

      expect(rig.port.calls, ['initialize', 'play']);
      expect(rig.controller.value.phase, PlaybackPhase.playing);
    });

    test('pause stops and reports paused', () async {
      final rig = _Rig();
      await rig.controller.play();

      await rig.controller.pause();

      expect(rig.port.calls.last, 'pause');
      expect(rig.controller.value.phase, PlaybackPhase.paused);
    });

    test('buffering is reported while playing', () async {
      final rig = _Rig();
      await rig.controller.play();

      rig.port.reportBuffering();

      expect(rig.controller.value.phase, PlaybackPhase.buffering);
    });

    test('playing again after the end starts from the beginning', () async {
      final rig = _Rig();
      await rig.controller.play();
      rig.port.reportEnded();
      expect(rig.controller.value.phase, PlaybackPhase.ended);

      await rig.controller.play();

      expect(rig.port.calls, contains('seekTo(0)'));
      expect(rig.controller.value.phase, PlaybackPhase.playing);
    });

    test('seeking is clamped to the length', () async {
      final rig = _Rig();
      await rig.controller.load();

      await rig.controller.seekTo(const Duration(seconds: 99));
      await rig.controller.seekTo(const Duration(seconds: -5));

      expect(rig.port.calls, ['initialize', 'seekTo(10000)', 'seekTo(0)']);
    });

    test('a decoder error while playing becomes a decode failure', () async {
      final rig = _Rig();
      await rig.controller.play();

      rig.port.reportError();

      expect(rig.controller.value.failure, PlaybackFailure.decodeFailed);
    });

    test('a play call that throws becomes a decode failure, not a crash',
        () async {
      final rig = _Rig();
      await rig.controller.load();
      rig.port.playError = StateError('boom');

      await rig.controller.play();

      expect(rig.controller.value.failure, PlaybackFailure.decodeFailed);
    });

    test('retry opens a fresh decoder after a failure', () async {
      final rig = _Rig();
      await rig.controller.play();
      rig.port.reportError();
      final first = rig.port;

      await rig.controller.retry();

      expect(first.disposed, isTrue);
      expect(rig.ports, hasLength(2));
      expect(rig.controller.value.phase, PlaybackPhase.playing);
    });

    test('retry after a missing file checks the file again', () async {
      final rig = _Rig(files: {});
      await rig.controller.play();
      expect(rig.controller.value.failure, PlaybackFailure.missingFile);

      rig.probe.files[_path] = mp4Head;
      await rig.controller.retry();

      expect(rig.controller.value.phase, PlaybackPhase.playing);
    });

    group('decoder budget', () {
      test('playing holds a slot; pausing, ending and failing give it back',
          () async {
        final budget = PlaybackBudget(maxActive: 2);
        final rig = _Rig(budget: budget);

        await rig.controller.play();
        expect(budget.holds('a'), isTrue);

        await rig.controller.pause();
        expect(budget.holds('a'), isFalse);

        await rig.controller.play();
        rig.port.reportEnded();
        expect(budget.holds('a'), isFalse);

        await rig.controller.play();
        expect(budget.holds('a'), isTrue);
        rig.port.reportError();
        expect(budget.holds('a'), isFalse);
      });

      test('a full budget is taken over and the loser is named', () async {
        final budget = PlaybackBudget(maxActive: 1)..acquire('other');
        final preempted = <String>[];
        final rig = _Rig(budget: budget, onPreempted: preempted.add);

        await rig.controller.play();

        expect(preempted, ['other']);
        expect(budget.holders, ['a']);
        expect(rig.controller.value.phase, PlaybackPhase.playing);
      });
    });

    group('dispose', () {
      test('releases the decoder and the slot', () async {
        final budget = PlaybackBudget();
        final rig = _Rig(budget: budget);
        await rig.controller.play();

        rig.controller.dispose();

        expect(rig.port.disposed, isTrue);
        expect(budget.activeCount, 0);
      });

      test('calls after dispose do nothing and do not throw', () async {
        final rig = _Rig();
        await rig.controller.load();
        rig.controller.dispose();

        await rig.controller.play();
        await rig.controller.pause();
        await rig.controller.seekTo(Duration.zero);
        await rig.controller.retry();
        rig.controller.dispose();

        expect(rig.ports, hasLength(1));
      });

      test('disposing while the decoder is still opening releases it',
          () async {
        final rig = _Rig();

        final opening = rig.controller.load();
        rig.controller.dispose();
        await opening;

        // The file check was in flight when it was disposed: no decoder.
        expect(rig.ports.every((port) => port.disposed), isTrue);
      });
    });
  });

  group('a published video', () {
    VideoPlaybackController remote({
      required RemoteVideoSourceResolver resolve,
      Object? initializeError,
      List<String>? opened,
      List<FakeVideoPlayerPort>? ports,
      PlaybackBudget? budget,
    }) {
      return VideoPlaybackController.remote(
        slotId: 'r',
        resolve: resolve,
        budget: budget,
        createPort: (source) {
          opened?.add(source);
          final port = FakeVideoPlayerPort(initializeError: initializeError);
          ports?.add(port);
          return port;
        },
      );
    }

    test('opens the address the lookup returns and plays it', () async {
      final opened = <String>[];
      final ports = <FakeVideoPlayerPort>[];
      final budget = PlaybackBudget();
      final controller = remote(
        resolve: () async => 'https://cdn.test/v.mp4',
        opened: opened,
        ports: ports,
        budget: budget,
      );

      await controller.play();

      expect(opened, ['https://cdn.test/v.mp4']);
      expect(ports.single.calls, ['initialize', 'play']);
      expect(controller.value.phase, PlaybackPhase.playing);
      expect(budget.holds('r'), isTrue);
      controller.dispose();
    });

    test('shows loading while the address is looked up', () async {
      final lookup = Completer<String>();
      final controller = remote(resolve: () => lookup.future);

      final playing = controller.play();
      await Future<void>.delayed(Duration.zero);

      expect(controller.value.phase, PlaybackPhase.loading);

      lookup.complete('https://cdn.test/v.mp4');
      await playing;
      expect(controller.value.phase, PlaybackPhase.playing);
      controller.dispose();
    });

    test('a video the viewer may not play fails with that reason', () async {
      final opened = <String>[];
      final controller = remote(
        resolve: () async =>
            throw const RemoteVideoUnavailable(PlaybackFailure.notApproved),
        opened: opened,
      );

      await controller.play();

      expect(
        controller.value,
        const PlaybackState.failed(PlaybackFailure.notApproved),
      );
      expect(opened, isEmpty, reason: 'no decoder for a refused video');
      controller.dispose();
    });

    test('a lookup that breaks reads as a network failure', () async {
      final controller = remote(resolve: () async => throw StateError('boom'));

      await controller.play();

      expect(
        controller.value,
        const PlaybackState.failed(PlaybackFailure.networkFailed),
      );
      controller.dispose();
    });

    test('a stream that will not open reads as a network failure', () async {
      final ports = <FakeVideoPlayerPort>[];
      final controller = remote(
        resolve: () async => 'https://cdn.test/v.mp4',
        initializeError: StateError('no route'),
        ports: ports,
      );

      await controller.play();

      expect(
        controller.value,
        const PlaybackState.failed(PlaybackFailure.networkFailed),
      );
      expect(ports.single.disposed, isTrue);
      controller.dispose();
    });

    test('retry asks for a fresh address', () async {
      var lookups = 0;
      final opened = <String>[];
      final controller = remote(
        resolve: () async {
          lookups++;
          if (lookups == 1) {
            throw StateError('offline');
          }
          return 'https://cdn.test/v$lookups.mp4';
        },
        opened: opened,
      );
      await controller.play();
      expect(controller.value.phase, PlaybackPhase.failed);

      await controller.retry();

      expect(lookups, 2);
      expect(opened, ['https://cdn.test/v2.mp4']);
      expect(controller.value.phase, PlaybackPhase.playing);
      controller.dispose();
    });

    test('disposing during the lookup opens nothing', () async {
      final lookup = Completer<String>();
      final opened = <String>[];
      final controller = remote(resolve: () => lookup.future, opened: opened);

      final playing = controller.play();
      await Future<void>.delayed(Duration.zero);
      controller.dispose();
      lookup.complete('https://cdn.test/v.mp4');
      await playing;

      expect(opened, isEmpty);
    });
  });
}
