import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/widgets.dart' show BuildContext, SizedBox, Widget;
import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/services/playback_budget.dart';
import 'package:jejaku/features/playback/services/playback_controller.dart';
import 'package:jejaku/features/playback/services/video_file_check.dart';
import 'package:jejaku/features/playback/services/video_player_port.dart';

/// Maps what a decoder reports to a [PlaybackState].
///
/// [started] is true once the person has pressed play at least once, so a
/// freshly opened video reads `ready` and a stopped one reads `paused`.
PlaybackState playbackStateFromPort(
  VideoPortValue value, {
  required bool started,
}) {
  if (value.hasError) {
    return const PlaybackState.failed(PlaybackFailure.decodeFailed);
  }
  if (!value.isInitialized) {
    return const PlaybackState(phase: PlaybackPhase.loading);
  }
  final duration = value.duration;
  final position = value.position > duration ? duration : value.position;
  if (value.isCompleted && !value.isPlaying) {
    return PlaybackState(
      phase: PlaybackPhase.ended,
      position: duration,
      duration: duration,
    );
  }
  final PlaybackPhase phase;
  if (value.isPlaying) {
    phase = value.isBuffering ? PlaybackPhase.buffering : PlaybackPhase.playing;
  } else {
    phase = started ? PlaybackPhase.paused : PlaybackPhase.ready;
  }
  return PlaybackState(phase: phase, position: position, duration: duration);
}

/// Looks up the address of a published video, just before it is opened.
///
/// Throws [RemoteVideoUnavailable] when the viewer may not play it; any other
/// error reads as "could not reach it".
typedef RemoteVideoSourceResolver = Future<String> Function();

/// A published video that cannot be played, and why.
class RemoteVideoUnavailable implements Exception {
  const RemoteVideoUnavailable(this.failure);

  final PlaybackFailure failure;

  @override
  String toString() => 'RemoteVideoUnavailable(${failure.name})';
}

/// Plays one video through a [VideoPlayerPort]: a local file, or a published
/// video streamed from an address looked up when it is opened.
///
/// A local file is checked before the decoder is touched. A remote video has
/// no file to check; its address is resolved fresh on every open, so a retry
/// also gets a new address. The decoder is opened
/// only when [load] or [play] is called and released on [dispose]. While
/// playing it holds a slot in the shared [PlaybackBudget]; if a focused
/// player takes that slot, [onPreempted] is told which player lost it.
///
/// No method throws: every problem becomes a `failed` state.
class VideoPlaybackController extends ValueNotifier<PlaybackState>
    implements PlaybackController {
  VideoPlaybackController({
    required this.path,
    required VideoPlayerPortFactory createPort,
    VideoFileProbe probe = const IoVideoFileProbe(),
    PlaybackBudget? budget,
    String? slotId,
    this.onPreempted,
  })  : _createPort = createPort,
        _probe = probe,
        _budget = budget,
        _remote = null,
        slotId = slotId ?? path,
        super(const PlaybackState());

  /// A published video, streamed from the address [resolve] returns.
  VideoPlaybackController.remote({
    required String this.slotId,
    required RemoteVideoSourceResolver resolve,
    required VideoPlayerPortFactory createPort,
    PlaybackBudget? budget,
    this.onPreempted,
  })  : path = '',
        _createPort = createPort,
        _probe = const IoVideoFileProbe(),
        _budget = budget,
        _remote = resolve,
        super(const PlaybackState());

  final String path;

  /// Name under which this player holds a decoder slot.
  final String slotId;

  /// Called with the id of a player that lost its slot to this one.
  final void Function(String preemptedId)? onPreempted;

  final VideoPlayerPortFactory _createPort;
  final VideoFileProbe _probe;
  final PlaybackBudget? _budget;
  final RemoteVideoSourceResolver? _remote;

  VideoPlayerPort? _port;
  Future<void>? _loading;
  bool _started = false;
  bool _disposed = false;

  /// Width divided by height of the picture, 16:9 until the video is open.
  double get aspectRatio => _port?.value.aspectRatio ?? 16 / 9;

  /// True once the decoder is open and [buildView] draws a picture.
  bool get hasView => _port != null && _port!.value.isInitialized;

  /// The picture, or an empty box until the video is open.
  Widget buildView(BuildContext context) =>
      hasView ? _port!.buildView(context) : const SizedBox.shrink();

  /// Checks the file and opens the decoder. Safe to call again: a running or
  /// finished load is reused, a failed one is retried by [retry].
  Future<void> load() {
    if (_disposed) {
      return Future<void>.value();
    }
    return _loading ??= _open();
  }

  Future<void> _open() async {
    _set(const PlaybackState(phase: PlaybackPhase.loading));
    final remote = _remote;
    final String source;
    if (remote == null) {
      final verdict = await checkVideoFile(path, probe: _probe);
      if (_disposed) {
        return;
      }
      final failure = verdict.failure;
      if (failure != null) {
        _set(PlaybackState.failed(failure));
        return;
      }
      source = path;
    } else {
      try {
        source = await remote();
      } on RemoteVideoUnavailable catch (unavailable) {
        _set(PlaybackState.failed(unavailable.failure));
        return;
      } on Object {
        _set(const PlaybackState.failed(PlaybackFailure.networkFailed));
        return;
      }
      if (_disposed) {
        return;
      }
    }
    final port = _createPort(source);
    try {
      await port.initialize();
    } on Object {
      port.dispose();
      if (!_disposed) {
        // A stream that will not open is most likely the connection; a
        // file that will not open is the format.
        _set(
          PlaybackState.failed(
            remote == null
                ? PlaybackFailure.unsupportedFormat
                : PlaybackFailure.networkFailed,
          ),
        );
      }
      return;
    }
    if (_disposed) {
      port.dispose();
      return;
    }
    _port = port..addListener(_onPortChanged);
    _onPortChanged();
  }

  void _onPortChanged() {
    final port = _port;
    if (_disposed || port == null) {
      return;
    }
    final next = playbackStateFromPort(port.value, started: _started);
    _set(next);
    if (!next.isActive) {
      _budget?.release(slotId);
    }
  }

  @override
  Future<void> play() async {
    if (_disposed) {
      return;
    }
    await load();
    final port = _port;
    if (_disposed || port == null || value.phase == PlaybackPhase.failed) {
      return;
    }
    try {
      if (value.phase == PlaybackPhase.ended) {
        // Seek first: the seek's own update would otherwise read as "not
        // playing" and give the slot back right after it was taken.
        await port.seekTo(Duration.zero);
      }
      final grant = _budget?.acquire(slotId, focused: true);
      final preempted = grant?.preemptedId;
      if (preempted != null) {
        onPreempted?.call(preempted);
      }
      _started = true;
      await port.play();
    } on Object {
      _fail(PlaybackFailure.decodeFailed);
    }
  }

  @override
  Future<void> pause() async {
    final port = _port;
    if (_disposed || port == null) {
      return;
    }
    _budget?.release(slotId);
    try {
      await port.pause();
    } on Object {
      _fail(PlaybackFailure.decodeFailed);
    }
  }

  @override
  Future<void> seekTo(Duration position) async {
    final port = _port;
    if (_disposed || port == null) {
      return;
    }
    final length = value.duration;
    final target = position < Duration.zero
        ? Duration.zero
        : (position > length ? length : position);
    try {
      await port.seekTo(target);
    } on Object {
      _fail(PlaybackFailure.decodeFailed);
    }
  }

  @override
  Future<void> retry() async {
    if (_disposed) {
      return;
    }
    _closePort();
    _loading = null;
    _started = false;
    await play();
  }

  void _fail(PlaybackFailure failure) {
    _budget?.release(slotId);
    _set(PlaybackState.failed(failure));
  }

  void _closePort() {
    _budget?.release(slotId);
    _port
      ?..removeListener(_onPortChanged)
      ..dispose();
    _port = null;
  }

  void _set(PlaybackState next) {
    if (!_disposed) {
      value = next;
    }
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _closePort();
    _disposed = true;
    super.dispose();
  }
}
