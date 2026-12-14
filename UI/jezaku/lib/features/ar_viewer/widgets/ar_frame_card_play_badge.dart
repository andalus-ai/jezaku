import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:material_ui/material_ui.dart';

/// The small round hint on a frame card's preview that says "tap to play",
/// shows a spinner while the video opens, and an error mark when it failed.
/// Purely visual: the card's own gesture handles the tap and its semantics
/// carry the meaning, so this is excluded from the semantics tree.
class ARFrameCardPlayBadge extends StatelessWidget {
  const ARFrameCardPlayBadge({required this.state, super.key});

  /// Null while no player exists yet.
  final PlaybackState? state;

  static const double size = 32;

  /// What the badge shows for [state], or null for nothing (while playing or
  /// paused-and-visible the picture speaks for itself).
  static ARFrameCardBadgeKind? kindFor(PlaybackState? state) {
    if (state == null) {
      return ARFrameCardBadgeKind.play;
    }
    return switch (state.phase) {
      PlaybackPhase.idle ||
      PlaybackPhase.ready ||
      PlaybackPhase.paused =>
        ARFrameCardBadgeKind.play,
      PlaybackPhase.ended => ARFrameCardBadgeKind.replay,
      PlaybackPhase.loading ||
      PlaybackPhase.buffering =>
        ARFrameCardBadgeKind.busy,
      PlaybackPhase.failed ||
      PlaybackPhase.unsupported =>
        ARFrameCardBadgeKind.error,
      PlaybackPhase.playing => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final kind = kindFor(state);
    if (kind == null) {
      return const SizedBox.shrink();
    }
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: Color(0x99000000),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: switch (kind) {
          ARFrameCardBadgeKind.busy => const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFFFFFFFF),
              ),
            ),
          ARFrameCardBadgeKind.play => const Icon(
              Icons.play_arrow_rounded,
              color: Color(0xFFFFFFFF),
              size: 22,
            ),
          ARFrameCardBadgeKind.replay => const Icon(
              Icons.replay_rounded,
              color: Color(0xFFFFFFFF),
              size: 20,
            ),
          ARFrameCardBadgeKind.error => const Icon(
              Icons.error_outline_rounded,
              color: Color(0xFFFFFFFF),
              size: 20,
            ),
        },
      ),
    );
  }
}

enum ARFrameCardBadgeKind { play, replay, busy, error }
