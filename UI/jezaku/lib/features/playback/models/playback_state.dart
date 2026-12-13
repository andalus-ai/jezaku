/// Where a video or model-animation player is in its life.
enum PlaybackPhase {
  /// Nothing loaded.
  idle,

  /// Opening the file or stream.
  loading,

  /// Loaded and stopped at the start (or at a seek position).
  ready,
  playing,
  paused,

  /// Playing but waiting for data.
  buffering,

  /// Reached the end and is not looping.
  ended,

  /// Could not be played; [PlaybackState.failure] says why.
  failed,

  /// This device or build cannot play this kind of content.
  unsupported,
}

/// Why playback failed. Each value has its own user-facing message.
enum PlaybackFailure {
  /// The local file is gone, empty or unreadable.
  missingFile,

  /// The container or codec is not one the device can decode.
  unsupportedFormat,

  /// The decoder started and then gave up.
  decodeFailed,

  /// A remote source could not be reached.
  networkFailed,

  /// The media is not approved for this viewer, so it must not be fetched.
  notApproved,
}

/// An immutable snapshot of a player. The widgets render it; controllers
/// produce it.
class PlaybackState {
  const PlaybackState({
    this.phase = PlaybackPhase.idle,
    this.failure,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.isLooping = false,
  }) : assert(
          (phase == PlaybackPhase.failed) == (failure != null),
          'A failure reason belongs to the failed phase and only to it.',
        );

  const PlaybackState.failed(PlaybackFailure reason)
      : this(phase: PlaybackPhase.failed, failure: reason);

  final PlaybackPhase phase;
  final PlaybackFailure? failure;
  final Duration position;
  final Duration duration;
  final bool isLooping;

  /// True while the player is using a decoder (playing or waiting for data).
  bool get isActive =>
      phase == PlaybackPhase.playing || phase == PlaybackPhase.buffering;

  /// A play control makes sense now.
  bool get canPlay =>
      phase == PlaybackPhase.ready ||
      phase == PlaybackPhase.paused ||
      phase == PlaybackPhase.ended;

  /// A pause control makes sense now.
  bool get canPause => isActive;

  /// The scrubber can be shown.
  bool get canSeek =>
      duration > Duration.zero &&
      (canPlay || phase == PlaybackPhase.playing);

  /// 0..1 of the way through, for a progress bar. 0 when the length is unknown.
  double get progress {
    if (duration <= Duration.zero) {
      return 0;
    }
    final fraction = position.inMicroseconds / duration.inMicroseconds;
    return fraction.clamp(0.0, 1.0).toDouble();
  }

  PlaybackState copyWith({
    PlaybackPhase? phase,
    PlaybackFailure? failure,
    Duration? position,
    Duration? duration,
    bool? isLooping,
  }) {
    final nextPhase = phase ?? this.phase;
    return PlaybackState(
      phase: nextPhase,
      failure: nextPhase == PlaybackPhase.failed ? failure ?? this.failure : null,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      isLooping: isLooping ?? this.isLooping,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PlaybackState &&
      other.phase == phase &&
      other.failure == failure &&
      other.position == position &&
      other.duration == duration &&
      other.isLooping == isLooping;

  @override
  int get hashCode => Object.hash(phase, failure, position, duration, isLooping);

  @override
  String toString() =>
      'PlaybackState($phase${failure == null ? '' : ' $failure'}, '
      '$position/$duration${isLooping ? ', loop' : ''})';
}
