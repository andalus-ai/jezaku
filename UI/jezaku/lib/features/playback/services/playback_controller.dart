import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:jejaku/features/playback/models/playback_state.dart';

/// What the playback widgets need from a player. A video controller (S4) and
/// a model-animation controller implement it; widgets and tests depend only on
/// this, so neither needs a plugin.
///
/// The value is the current [PlaybackState]. Controllers never throw from the
/// methods below: a problem becomes a `failed` state the widgets can show.
abstract interface class PlaybackController
    implements ValueListenable<PlaybackState> {
  /// Starts or resumes. From `ended` it starts again from the beginning.
  Future<void> play();

  Future<void> pause();

  /// Moves to [position], clamped to the known length.
  Future<void> seekTo(Duration position);

  /// Tries again after a `failed` state (re-opens the source).
  Future<void> retry();

  /// Releases the decoder. The controller must not be used afterwards.
  void dispose();
}
