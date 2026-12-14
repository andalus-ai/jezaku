import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/services/playback_controller.dart';

/// A [PlaybackController] driven by the test: it records every call and moves
/// to simple, predictable states, with no plugin and no timers.
class FakePlaybackController extends ValueNotifier<PlaybackState>
    implements PlaybackController {
  FakePlaybackController([PlaybackState initial = const PlaybackState()])
      : super(initial);

  final List<String> calls = <String>[];
  bool disposed = false;

  /// Sets the state directly, as a real controller would on a plugin event.
  void emit(PlaybackState state) => value = state;

  @override
  Future<void> play() async {
    calls.add('play');
    value = value.copyWith(
      phase: PlaybackPhase.playing,
      position: value.phase == PlaybackPhase.ended
          ? Duration.zero
          : value.position,
    );
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    value = value.copyWith(phase: PlaybackPhase.paused);
  }

  @override
  Future<void> seekTo(Duration position) async {
    calls.add('seekTo(${position.inMilliseconds})');
    final max = value.duration;
    final clamped = position < Duration.zero
        ? Duration.zero
        : (position > max ? max : position);
    value = value.copyWith(position: clamped);
  }

  @override
  Future<void> retry() async {
    calls.add('retry');
    value = value.copyWith(phase: PlaybackPhase.loading);
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}
