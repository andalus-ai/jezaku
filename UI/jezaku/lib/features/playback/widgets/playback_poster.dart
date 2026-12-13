import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// A still image with a play button on top. Shown instead of a live player
/// when the frame is not the one playing, so a hidden or idle video costs no
/// decoder. The whole poster is one button.
class PlaybackPoster extends StatelessWidget {
  const PlaybackPoster({
    required this.child,
    required this.onPlay,
    this.semanticLabel,
    super.key,
  });

  /// The poster image (or any placeholder).
  final Widget child;

  final VoidCallback onPlay;

  /// Spoken name of the button. Defaults to "Play video".
  final String? semanticLabel;

  static const double buttonSize = 56;

  @override
  Widget build(BuildContext context) {
    final label = semanticLabel ?? context.l10n.playbackPlayVideo;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onPlay,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onPlay,
                child: Center(
                  child: Container(
                    width: buttonSize,
                    height: buttonSize,
                    decoration: const BoxDecoration(
                      color: Color(0x99000000),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Color(0xFFFFFFFF),
                      size: 36,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
