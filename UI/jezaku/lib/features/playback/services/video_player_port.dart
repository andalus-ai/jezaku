import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/widgets.dart' show BuildContext, Widget;

/// What a video decoder reports. Plain values, so the controller's mapping to
/// [PlaybackState] is testable without the plugin.
class VideoPortValue {
  const VideoPortValue({
    this.isInitialized = false,
    this.isPlaying = false,
    this.isBuffering = false,
    this.isCompleted = false,
    this.hasError = false,
    this.aspectRatio = 16 / 9,
    this.position = Duration.zero,
    this.duration = Duration.zero,
  });

  final bool isInitialized;
  final bool isPlaying;
  final bool isBuffering;
  final bool isCompleted;
  final bool hasError;

  /// Width divided by height of the picture. 16:9 until the size is known.
  final double aspectRatio;
  final Duration position;
  final Duration duration;
}

/// The part of a video plugin the app uses. The real implementation wraps
/// `video_player` (`PluginVideoPlayerPort`); tests use a fake.
///
/// A port notifies its listeners whenever [value] changes.
abstract interface class VideoPlayerPort implements Listenable {
  VideoPortValue get value;

  /// Opens the source. Throws when it cannot be opened.
  Future<void> initialize();

  Future<void> play();

  Future<void> pause();

  Future<void> seekTo(Duration position);

  /// The picture. Only valid after [initialize] succeeded.
  Widget buildView(BuildContext context);

  void dispose();
}

typedef VideoPlayerPortFactory = VideoPlayerPort Function(String path);
