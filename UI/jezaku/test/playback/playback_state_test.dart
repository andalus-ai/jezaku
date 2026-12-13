import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/playback/models/playback_state.dart';

void main() {
  group('PlaybackState', () {
    test('starts idle with nothing to play or pause', () {
      const state = PlaybackState();

      expect(state.phase, PlaybackPhase.idle);
      expect(state.canPlay, isFalse);
      expect(state.canPause, isFalse);
      expect(state.canSeek, isFalse);
      expect(state.isActive, isFalse);
      expect(state.progress, 0);
    });

    test('play and pause controls follow the phase', () {
      const expectations = {
        PlaybackPhase.idle: (play: false, pause: false),
        PlaybackPhase.loading: (play: false, pause: false),
        PlaybackPhase.ready: (play: true, pause: false),
        PlaybackPhase.playing: (play: false, pause: true),
        PlaybackPhase.paused: (play: true, pause: false),
        PlaybackPhase.buffering: (play: false, pause: true),
        PlaybackPhase.ended: (play: true, pause: false),
        PlaybackPhase.unsupported: (play: false, pause: false),
      };

      for (final entry in expectations.entries) {
        final state = PlaybackState(phase: entry.key);
        expect(state.canPlay, entry.value.play, reason: '${entry.key} canPlay');
        expect(
          state.canPause,
          entry.value.pause,
          reason: '${entry.key} canPause',
        );
      }
    });

    test('a failed state offers neither play nor pause and keeps its reason',
        () {
      const state = PlaybackState.failed(PlaybackFailure.missingFile);

      expect(state.phase, PlaybackPhase.failed);
      expect(state.failure, PlaybackFailure.missingFile);
      expect(state.canPlay, isFalse);
      expect(state.canPause, isFalse);
    });

    test('playing and buffering use a decoder', () {
      expect(const PlaybackState(phase: PlaybackPhase.playing).isActive, isTrue);
      expect(
        const PlaybackState(phase: PlaybackPhase.buffering).isActive,
        isTrue,
      );
      expect(const PlaybackState(phase: PlaybackPhase.paused).isActive, isFalse);
    });

    test('seeking needs a known length and a loaded player', () {
      const loaded = PlaybackState(
        phase: PlaybackPhase.paused,
        duration: Duration(seconds: 10),
      );
      expect(loaded.canSeek, isTrue);
      expect(
        loaded.copyWith(phase: PlaybackPhase.playing).canSeek,
        isTrue,
      );
      expect(loaded.copyWith(phase: PlaybackPhase.loading).canSeek, isFalse);
      expect(loaded.copyWith(duration: Duration.zero).canSeek, isFalse);
    });

    test('progress is a clamped fraction and 0 for an unknown length', () {
      const half = PlaybackState(
        phase: PlaybackPhase.playing,
        position: Duration(seconds: 5),
        duration: Duration(seconds: 10),
      );
      expect(half.progress, 0.5);
      expect(half.copyWith(position: const Duration(seconds: 15)).progress, 1);
      expect(
        half.copyWith(position: const Duration(seconds: -3)).progress,
        0,
      );
      expect(half.copyWith(duration: Duration.zero).progress, 0);
    });

    test('copyWith keeps the failure only while failed', () {
      const failed = PlaybackState.failed(PlaybackFailure.decodeFailed);

      final retrying = failed.copyWith(phase: PlaybackPhase.loading);
      expect(retrying.failure, isNull);
      expect(retrying.phase, PlaybackPhase.loading);

      final stillFailed = failed.copyWith(position: const Duration(seconds: 1));
      expect(stillFailed.failure, PlaybackFailure.decodeFailed);
    });

    test('a failure reason without the failed phase is rejected', () {
      expect(
        () => PlaybackState(failure: PlaybackFailure.networkFailed),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => PlaybackState(phase: PlaybackPhase.failed),
        throwsA(isA<AssertionError>()),
      );
    });

    test('equal values are equal', () {
      const a = PlaybackState(
        phase: PlaybackPhase.playing,
        position: Duration(seconds: 1),
        duration: Duration(seconds: 4),
        isLooping: true,
      );
      const b = PlaybackState(
        phase: PlaybackPhase.playing,
        position: Duration(seconds: 1),
        duration: Duration(seconds: 4),
        isLooping: true,
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(a.copyWith(isLooping: false)));
    });
  });
}
