import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter/widgets.dart'
    show BuildContext, Key, SizedBox, Widget;
import 'package:jejaku/features/playback/services/video_file_check.dart';
import 'package:jejaku/features/playback/services/video_player_port.dart';

/// A decoder the test drives by hand.
class FakeVideoPlayerPort implements VideoPlayerPort {
  FakeVideoPlayerPort({
    this.initializeError,
    this.duration = const Duration(seconds: 10),
    this.aspectRatio = 16 / 9,
  });

  final Object? initializeError;
  final Duration duration;
  final double aspectRatio;

  final List<String> calls = <String>[];
  final List<VoidCallback> _listeners = <VoidCallback>[];
  bool disposed = false;
  Object? playError;

  VideoPortValue _value = const VideoPortValue();

  @override
  VideoPortValue get value => _value;

  /// Replaces the reported value and notifies listeners, like a plugin event.
  void emit(VideoPortValue value) {
    _value = value;
    for (final listener in List<VoidCallback>.of(_listeners)) {
      listener();
    }
  }

  VideoPortValue _with({
    bool? isPlaying,
    bool? isBuffering,
    bool? isCompleted,
    bool? hasError,
    Duration? position,
  }) {
    return VideoPortValue(
      isInitialized: true,
      isPlaying: isPlaying ?? _value.isPlaying,
      isBuffering: isBuffering ?? _value.isBuffering,
      isCompleted: isCompleted ?? _value.isCompleted,
      hasError: hasError ?? _value.hasError,
      aspectRatio: aspectRatio,
      position: position ?? _value.position,
      duration: duration,
    );
  }

  void reportBuffering() => emit(_with(isPlaying: true, isBuffering: true));

  void reportEnded() => emit(
        _with(isPlaying: false, isCompleted: true, position: duration),
      );

  void reportError() => emit(_with(hasError: true));

  @override
  Future<void> initialize() async {
    calls.add('initialize');
    if (initializeError != null) {
      throw initializeError!;
    }
    _value = _with();
  }

  @override
  Future<void> play() async {
    calls.add('play');
    if (playError != null) {
      throw playError!;
    }
    emit(_with(isPlaying: true, isBuffering: false, isCompleted: false));
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    emit(_with(isPlaying: false));
  }

  @override
  Future<void> seekTo(Duration position) async {
    calls.add('seekTo(${position.inMilliseconds})');
    emit(_with(position: position, isCompleted: false));
  }

  @override
  Widget buildView(BuildContext context) =>
      const SizedBox(key: Key('fake_video_view'));

  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  @override
  void dispose() {
    calls.add('dispose');
    disposed = true;
  }
}

/// Answers from a map instead of the disk.
class FakeVideoFileProbe implements VideoFileProbe {
  FakeVideoFileProbe(this.files);

  /// Path to file content. A missing key is a missing file.
  final Map<String, List<int>> files;

  @override
  Future<int?> length(String path) async => files[path]?.length;

  @override
  Future<List<int>> readHead(String path, int count) async {
    final bytes = files[path] ?? const <int>[];
    return bytes.take(count).toList();
  }
}

/// The first bytes of an MP4: box size, "ftyp", brand.
const List<int> mp4Head = <int>[
  0x00, 0x00, 0x00, 0x18, //
  0x66, 0x74, 0x79, 0x70, // ftyp
  0x69, 0x73, 0x6F, 0x6D, // isom
  0x00, 0x00, 0x02, 0x00,
];
