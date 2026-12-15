import 'dart:async';

import 'package:ar_engine/ar_engine.dart';

/// A deterministic [ARModelAnimationController] for tests.
///
/// Time only moves when the test calls [advance], so there are no timers and
/// no flakiness. It follows the controller contract exactly, which makes it
/// the reference the contract check is validated against.
class FakeARModelAnimationController implements ARModelAnimationController {
  FakeARModelAnimationController(List<ARModelAnimationClip> clips)
      : clips = List<ARModelAnimationClip>.unmodifiable(clips);

  @override
  final List<ARModelAnimationClip> clips;

  final StreamController<ARModelAnimationState> _states =
      StreamController<ARModelAnimationState>.broadcast(sync: true);
  ARModelAnimationState _state = const ARModelAnimationState.idle();
  bool _disposed = false;

  /// Every call made, in order, for assertions such as `['play(0)', 'pause']`.
  final List<String> calls = <String>[];

  bool get isDisposed => _disposed;

  @override
  ARModelAnimationState get state => _state;

  @override
  Stream<ARModelAnimationState> get stateStream => _states.stream;

  /// Move the clock forward. Only a playing clip advances.
  void advance(Duration elapsed) {
    _ensureActive();
    if (!_state.isPlaying) return;
    final delta = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    var position = _state.positionSeconds + delta * _state.speed;
    final duration = _state.durationSeconds;
    if (_state.loop) {
      if (duration > 0) position = position % duration;
      _emit(_copy(positionSeconds: position));
      return;
    }
    if (position >= duration) {
      _emit(
        _copy(
          phase: ARModelAnimationPhase.completed,
          positionSeconds: duration,
        ),
      );
      return;
    }
    _emit(_copy(positionSeconds: position));
  }

  @override
  Future<void> play(
    ARModelAnimationClip clip, {
    bool loop = false,
    double speed = 1,
  }) async {
    _ensureActive();
    calls.add('play(${clip.index})');
    final known = clips.any((candidate) => candidate.index == clip.index);
    if (!known) {
      throw ArgumentError.value(clip, 'clip', 'is not a clip of this model');
    }
    final started = ARModelAnimationState(
      phase: ARModelAnimationPhase.playing,
      clipIndex: clip.index,
      durationSeconds: clip.durationSeconds,
      loop: loop,
      speed: clampModelAnimationSpeed(speed),
    );
    final finishesAtOnce = !loop && clip.durationSeconds <= 0;
    _emit(
      finishesAtOnce
          ? ARModelAnimationState(
              phase: ARModelAnimationPhase.completed,
              clipIndex: clip.index,
              durationSeconds: clip.durationSeconds,
              speed: started.speed,
            )
          : started,
    );
  }

  @override
  Future<void> pause() async {
    _ensureActive();
    calls.add('pause');
    if (_state.isPlaying) {
      _emit(_copy(phase: ARModelAnimationPhase.paused));
    }
  }

  @override
  Future<void> resume() async {
    _ensureActive();
    calls.add('resume');
    switch (_state.phase) {
      case ARModelAnimationPhase.paused:
        _emit(_copy(phase: ARModelAnimationPhase.playing));
      case ARModelAnimationPhase.completed:
        _emit(
          _copy(phase: ARModelAnimationPhase.playing, positionSeconds: 0),
        );
      case ARModelAnimationPhase.idle:
      case ARModelAnimationPhase.playing:
      case ARModelAnimationPhase.failed:
        break;
    }
  }

  @override
  Future<void> seek(double positionSeconds) async {
    _ensureActive();
    calls.add('seek');
    if (!_state.hasClip) {
      throw StateError('Cannot seek: no clip is selected.');
    }
    final duration = _state.durationSeconds;
    final raw = positionSeconds.isFinite ? positionSeconds : 0.0;
    final target = raw < 0 ? 0.0 : (raw > duration ? duration : raw);
    final wasCompleted = _state.phase == ARModelAnimationPhase.completed;
    _emit(
      _copy(
        positionSeconds: target,
        phase: wasCompleted && target < duration
            ? ARModelAnimationPhase.paused
            : _state.phase,
      ),
    );
  }

  @override
  Future<void> stop() async {
    _ensureActive();
    calls.add('stop');
    _emit(const ARModelAnimationState.idle());
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    calls.add('dispose');
    await _states.close();
  }

  ARModelAnimationState _copy({
    ARModelAnimationPhase? phase,
    double? positionSeconds,
  }) {
    return ARModelAnimationState(
      phase: phase ?? _state.phase,
      clipIndex: _state.clipIndex,
      positionSeconds: positionSeconds ?? _state.positionSeconds,
      durationSeconds: _state.durationSeconds,
      loop: _state.loop,
      speed: _state.speed,
      errorMessage: _state.errorMessage,
    );
  }

  void _emit(ARModelAnimationState next) {
    if (next == _state) return;
    _state = next;
    _states.add(next);
  }

  void _ensureActive() {
    if (_disposed) {
      throw StateError('FakeARModelAnimationController has been disposed.');
    }
  }
}
