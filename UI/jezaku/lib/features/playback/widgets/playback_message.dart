import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/presentation/playback_text.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

/// Says why a video cannot play, with a retry button when a retry can help.
/// Draws nothing for any state that is not `failed` or `unsupported`.
class PlaybackMessage extends StatelessWidget {
  const PlaybackMessage({required this.state, this.onRetry, super.key});

  final PlaybackState state;

  /// Called by the retry button. Without it no button is shown.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final String text;
    var canRetry = false;
    if (state.phase == PlaybackPhase.failed) {
      final failure = state.failure!;
      text = playbackFailureText(l10n, failure);
      canRetry = playbackFailureIsRetryable(failure);
    } else if (state.phase == PlaybackPhase.unsupported) {
      text = l10n.playbackUnsupported;
    } else {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(JzSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          if (canRetry && onRetry != null) ...[
            const SizedBox(height: JzSpacing.sm),
            TextButton(onPressed: onRetry, child: Text(l10n.playbackRetry)),
          ],
        ],
      ),
    );
  }
}
