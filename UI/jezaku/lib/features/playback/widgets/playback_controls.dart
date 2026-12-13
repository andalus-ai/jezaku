import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/presentation/playback_text.dart';
import 'package:jejaku/features/playback/services/playback_controller.dart';
import 'package:jejaku/features/playback/widgets/playback_message.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

/// Play/pause (or replay) button, a seek bar and the elapsed/total time for a
/// [PlaybackController]. While the video opens or buffers it shows a spinner
/// with a spoken name; when playback failed or is unsupported it shows the
/// reason instead (see [PlaybackMessage]).
class PlaybackControls extends StatelessWidget {
  const PlaybackControls({required this.controller, super.key});

  final PlaybackController controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlaybackState>(
      valueListenable: controller,
      builder: (context, state, _) {
        if (state.phase == PlaybackPhase.failed ||
            state.phase == PlaybackPhase.unsupported) {
          return PlaybackMessage(state: state, onRetry: controller.retry);
        }
        return _Transport(controller: controller, state: state);
      },
    );
  }
}

class _Transport extends StatefulWidget {
  const _Transport({required this.controller, required this.state});

  final PlaybackController controller;
  final PlaybackState state;

  @override
  State<_Transport> createState() => _TransportState();
}

class _TransportState extends State<_Transport> {
  /// While the thumb is being dragged, the bar follows the finger instead of
  /// the player, and the seek happens once on release.
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = widget.state;
    final theme = Theme.of(context);
    final busy = state.phase == PlaybackPhase.loading ||
        state.phase == PlaybackPhase.buffering;

    final String actionLabel;
    final IconData actionIcon;
    final VoidCallback? action;
    if (state.phase == PlaybackPhase.ended) {
      actionLabel = l10n.playbackReplay;
      actionIcon = Icons.replay_rounded;
      action = widget.controller.play;
    } else if (state.canPause) {
      actionLabel = l10n.playbackPause;
      actionIcon = Icons.pause_rounded;
      action = widget.controller.pause;
    } else {
      actionLabel = l10n.playbackPlay;
      actionIcon = Icons.play_arrow_rounded;
      action = state.canPlay ? widget.controller.play : null;
    }

    final shownProgress = _drag ?? state.progress;
    final shownPosition = _drag == null
        ? state.position
        : Duration(
            microseconds: (state.duration.inMicroseconds * _drag!).round(),
          );
    final valueText = l10n.playbackPositionValue(
      formatPlaybackTime(shownPosition),
      formatPlaybackTime(state.duration),
    );

    return Row(
      children: [
        IconButton(
          tooltip: actionLabel,
          onPressed: action,
          icon: Icon(actionIcon),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        ),
        if (busy)
          Semantics(
            label: state.phase == PlaybackPhase.loading
                ? l10n.playbackLoading
                : l10n.playbackBuffering,
            child: const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        Expanded(
          child: state.canSeek
              ? Semantics(
                  label: l10n.playbackPosition,
                  child: Slider(
                    value: shownProgress.clamp(0.0, 1.0).toDouble(),
                    semanticFormatterCallback: (_) => valueText,
                    onChanged: (value) => setState(() => _drag = value),
                    onChangeEnd: (value) {
                      setState(() => _drag = null);
                      widget.controller.seekTo(
                        Duration(
                          microseconds:
                              (state.duration.inMicroseconds * value).round(),
                        ),
                      );
                    },
                  ),
                )
              : const SizedBox.shrink(),
        ),
        if (state.duration > Duration.zero)
          Padding(
            padding: const EdgeInsets.only(right: JzSpacing.sm),
            child: Text(
              '${formatPlaybackTime(shownPosition)} / '
              '${formatPlaybackTime(state.duration)}',
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}
