import '../ar_model_animation_info.dart';

/// Slowest and fastest playback speed a controller accepts.
const double minModelAnimationSpeed = 0.1;
const double maxModelAnimationSpeed = 4;

/// [speed] limited to the supported range. NaN and infinities mean normal
/// speed.
double clampModelAnimationSpeed(double speed) {
  if (!speed.isFinite) return 1;
  if (speed < minModelAnimationSpeed) return minModelAnimationSpeed;
  if (speed > maxModelAnimationSpeed) return maxModelAnimationSpeed;
  return speed;
}

/// Where a model's clip playback is.
enum ARModelAnimationPhase {
  /// No clip selected; the model shows its rest pose.
  idle,

  /// A clip is advancing.
  playing,

  /// A clip is selected and held at [ARModelAnimationState.positionSeconds].
  paused,

  /// A clip that does not loop reached its end and holds the last frame.
  completed,

  /// The renderer could not play the clip. See
  /// [ARModelAnimationState.errorMessage].
  failed,
}

/// Immutable snapshot of a model's clip playback.
class ARModelAnimationState {
  const ARModelAnimationState({
    this.phase = ARModelAnimationPhase.idle,
    this.clipIndex,
    this.positionSeconds = 0,
    this.durationSeconds = 0,
    this.loop = false,
    this.speed = 1,
    this.errorMessage,
  });

  /// Nothing selected.
  const ARModelAnimationState.idle() : this();

  final ARModelAnimationPhase phase;

  /// [ARModelAnimationClip.index] of the selected clip, null when idle.
  final int? clipIndex;

  final double positionSeconds;
  final double durationSeconds;
  final bool loop;
  final double speed;

  /// Set only in [ARModelAnimationPhase.failed].
  final String? errorMessage;

  bool get isPlaying => phase == ARModelAnimationPhase.playing;

  /// Whether a clip is selected, so seeking is allowed.
  bool get hasClip =>
      phase == ARModelAnimationPhase.playing ||
      phase == ARModelAnimationPhase.paused ||
      phase == ARModelAnimationPhase.completed;

  /// How far through the clip, 0 to 1. 0 for a clip with no length.
  double get progress {
    if (durationSeconds <= 0) return 0;
    final value = positionSeconds / durationSeconds;
    if (value < 0) return 0;
    if (value > 1) return 1;
    return value;
  }

  @override
  bool operator ==(Object other) {
    return other is ARModelAnimationState &&
        other.phase == phase &&
        other.clipIndex == clipIndex &&
        other.positionSeconds == positionSeconds &&
        other.durationSeconds == durationSeconds &&
        other.loop == loop &&
        other.speed == speed &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode => Object.hash(
        phase,
        clipIndex,
        positionSeconds,
        durationSeconds,
        loop,
        speed,
        errorMessage,
      );

  @override
  String toString() => 'ARModelAnimationState(${phase.name}, '
      'clip:$clipIndex, $positionSeconds/${durationSeconds}s, '
      'loop:$loop, x$speed${errorMessage == null ? '' : ', $errorMessage'})';
}

/// Plays the clips of one model node.
///
/// Renderers that can skin a model and drive morph targets implement this;
/// others never hand one out (see `ARCapabilities.supportsModelAnimation`),
/// and apps use idle motion presets instead.
///
/// Rules every implementation follows (the testkit's
/// `verifyModelAnimationControllerContract` checks them):
///
/// - [state] is always current. [stateStream] is a broadcast stream that
///   emits whenever the state changes and never repeats an equal state. It
///   does not replay the current state to new listeners.
/// - [play] must be given one of [clips] (matched by
///   [ARModelAnimationClip.index]), otherwise it throws [ArgumentError]. It
///   replaces whatever was playing and starts at 0. [speed] is clamped with
///   [clampModelAnimationSpeed].
/// - A looping clip never completes; its position wraps. A clip that does
///   not loop stops on its last frame in [ARModelAnimationPhase.completed].
///   A non-looping clip with no length completes at once.
/// - [pause] only affects a playing clip. [resume] continues a paused clip,
///   and restarts a completed one from 0. Both are otherwise no-ops.
/// - [seek] clamps to 0..duration and throws [StateError] unless a clip is
///   selected ([ARModelAnimationState.hasClip]). Seeking a completed clip
///   to before its end leaves it paused there.
/// - [stop] returns to the rest pose and [ARModelAnimationPhase.idle]. It is
///   a no-op when already idle.
/// - [dispose] is idempotent and closes [stateStream]. Every other call
///   after it throws [StateError].
///
/// The controller does not know about reduced motion or tracking quality:
/// the caller pauses or stops it, as it does with idle motion.
abstract interface class ARModelAnimationController {
  /// The clips the model declares, in file order.
  List<ARModelAnimationClip> get clips;

  ARModelAnimationState get state;

  Stream<ARModelAnimationState> get stateStream;

  Future<void> play(
    ARModelAnimationClip clip, {
    bool loop = false,
    double speed = 1,
  });

  Future<void> pause();

  Future<void> resume();

  Future<void> seek(double positionSeconds);

  Future<void> stop();

  Future<void> dispose();
}
