import 'dart:io';

import 'package:flutter/widgets.dart' show BuildContext, Widget, VoidCallback;
import 'package:jejaku/features/playback/services/video_player_port.dart';
import 'package:video_player/video_player.dart';

/// [VideoPlayerPort] backed by the `video_player` plugin, playing a local
/// file or, when given an http(s) address, a stream. Thin on purpose: all decisions live in `VideoPlaybackController`.
/// This class is exercised only on a device or emulator.
class PluginVideoPlayerPort implements VideoPlayerPort {
  PluginVideoPlayerPort(String source)
      : _controller = isStreamSource(source)
            ? VideoPlayerController.networkUrl(
                Uri.parse(source),
                // Playback never takes audio focus from the rest of the phone.
                videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
              )
            : VideoPlayerController.file(
                File(source),
                videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
              );

  /// Whether [source] is an address to stream rather than a file path.
  static bool isStreamSource(String source) {
    final lower = source.toLowerCase();
    return lower.startsWith('https://') || lower.startsWith('http://');
  }

  final VideoPlayerController _controller;

  @override
  VideoPortValue get value {
    final v = _controller.value;
    return VideoPortValue(
      isInitialized: v.isInitialized,
      isPlaying: v.isPlaying,
      isBuffering: v.isBuffering,
      isCompleted: v.isCompleted,
      hasError: v.hasError,
      aspectRatio: v.isInitialized && v.aspectRatio > 0 ? v.aspectRatio : 16 / 9,
      position: v.position,
      duration: v.duration,
    );
  }

  @override
  Future<void> initialize() async {
    await _controller.initialize();
    // Recordings are silent today; keep them muted until audio playback has
    // its own control (S13).
    await _controller.setVolume(0);
  }

  @override
  Future<void> play() => _controller.play();

  @override
  Future<void> pause() => _controller.pause();

  @override
  Future<void> seekTo(Duration position) => _controller.seekTo(position);

  @override
  Widget buildView(BuildContext context) => VideoPlayer(_controller);

  @override
  void addListener(VoidCallback listener) => _controller.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _controller.removeListener(listener);

  @override
  void dispose() => _controller.dispose();
}
