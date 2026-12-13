import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/l10n/l10n.dart';

/// Clock text for a position or length: `0:05`, `12:30`, `1:02:03`.
/// Negative values show as zero.
String formatPlaybackTime(Duration value) {
  final totalSeconds = value.isNegative ? 0 : value.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:$ss';
  }
  return '$minutes:$ss';
}

/// The sentence shown when playback failed.
String playbackFailureText(AppLocalizations l10n, PlaybackFailure failure) {
  return switch (failure) {
    PlaybackFailure.missingFile => l10n.playbackFailureMissingFile,
    PlaybackFailure.unsupportedFormat => l10n.playbackFailureUnsupportedFormat,
    PlaybackFailure.decodeFailed => l10n.playbackFailureDecodeFailed,
    PlaybackFailure.networkFailed => l10n.playbackFailureNetworkFailed,
    PlaybackFailure.notApproved => l10n.playbackFailureNotApproved,
  };
}

/// Whether trying again can help. A missing file, an unsupported format and
/// a video the viewer may not see will not change on a second attempt.
bool playbackFailureIsRetryable(PlaybackFailure failure) {
  return failure == PlaybackFailure.decodeFailed ||
      failure == PlaybackFailure.networkFailed;
}
