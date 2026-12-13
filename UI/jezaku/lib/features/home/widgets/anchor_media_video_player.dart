import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/services/video_playback_controller.dart';
import 'package:jejaku/features/playback/states/playback_providers.dart';
import 'package:jejaku/features/playback/widgets/playback_controls.dart';
import 'package:jejaku/features/playback/widgets/playback_poster.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing;
import 'package:material_ui/material_ui.dart';

/// Plays the recording at [filePath] in place of its still preview.
///
/// Nothing is opened until the person presses play, so a sheet that is only
/// glanced at costs no decoder. While the file opens, or when it cannot be
/// played, the [poster] stays visible and the controls say what is going on.
class AnchorMediaVideoPlayer extends ConsumerStatefulWidget {
  const AnchorMediaVideoPlayer({
    required this.filePath,
    required this.poster,
    super.key,
  });

  final String filePath;

  /// What is shown before and instead of the picture.
  final Widget poster;

  /// The picture never gets taller than a 1:2 portrait or wider than 16:9.
  static const double minAspectRatio = 0.5;
  static const double maxAspectRatio = 16 / 9;

  @override
  ConsumerState<AnchorMediaVideoPlayer> createState() =>
      _AnchorMediaVideoPlayerState();
}

class _AnchorMediaVideoPlayerState
    extends ConsumerState<AnchorMediaVideoPlayer> {
  VideoPlaybackController? _controller;

  void _start() {
    final controller = VideoPlaybackController(
      path: widget.filePath,
      createPort: ref.read(videoPlayerPortFactoryProvider),
      probe: ref.read(videoFileProbeProvider),
      budget: ref.read(playbackBudgetProvider),
    );
    setState(() => _controller = controller);
    controller.play();
  }

  @override
  void didUpdateWidget(AnchorMediaVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filePath != widget.filePath) {
      _controller?.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return _frame(
        16 / 9,
        PlaybackPoster(onPlay: _start, child: widget.poster),
      );
    }
    return ValueListenableBuilder<PlaybackState>(
      valueListenable: controller,
      builder: (context, state, _) {
        final showVideo = controller.hasView &&
            state.phase != PlaybackPhase.failed &&
            state.phase != PlaybackPhase.unsupported;
        final ratio = showVideo
            ? controller.aspectRatio
                .clamp(
                  AnchorMediaVideoPlayer.minAspectRatio,
                  AnchorMediaVideoPlayer.maxAspectRatio,
                )
                .toDouble()
            : 16 / 9;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _frame(
              ratio,
              showVideo ? controller.buildView(context) : widget.poster,
            ),
            const SizedBox(height: JzSpacing.sm),
            PlaybackControls(controller: controller),
          ],
        );
      },
    );
  }

  Widget _frame(double ratio, Widget child) {
    return AspectRatio(
      aspectRatio: ratio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(JzRadius.sm),
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: child,
        ),
      ),
    );
  }
}
