/// How long a published video may be.
///
/// Product decision: a video is capped at 30 seconds by default, with a hard
/// ceiling of 60 seconds that the media service enforces too. These are the
/// same numbers on both sides; change them together.
const Duration defaultVideoCap = Duration(seconds: 30);
const Duration videoHardCeiling = Duration(seconds: 60);

/// What a video's length means for publishing it.
enum VideoDurationVerdict {
  /// Within the cap.
  ok,

  /// Longer than the cap but within the ceiling. Publishable only where the
  /// person has been allowed the longer length.
  overCap,

  /// Longer than the ceiling. Never publishable; the person has to trim it.
  overCeiling,

  /// The length is not known (or is zero). The service would take it without
  /// a duration, but the app does not publish what it could not measure.
  unknown,
}

/// Judges [duration] against [cap] and [videoHardCeiling].
VideoDurationVerdict assessVideoDuration(
  Duration? duration, {
  Duration cap = defaultVideoCap,
}) {
  if (duration == null || duration <= Duration.zero) {
    return VideoDurationVerdict.unknown;
  }
  if (duration > videoHardCeiling) {
    return VideoDurationVerdict.overCeiling;
  }
  // A cap above the ceiling cannot be honoured: the ceiling still wins.
  final effectiveCap = cap > videoHardCeiling ? videoHardCeiling : cap;
  if (duration > effectiveCap) {
    return VideoDurationVerdict.overCap;
  }
  return VideoDurationVerdict.ok;
}

/// Whether a video with this [verdict] may be published.
///
/// [allowLonger] is the person's opt-in to the longer length up to the
/// ceiling; it never lifts the ceiling itself.
bool mayPublishVideo(VideoDurationVerdict verdict, {bool allowLonger = false}) {
  switch (verdict) {
    case VideoDurationVerdict.ok:
      return true;
    case VideoDurationVerdict.overCap:
      return allowLonger;
    case VideoDurationVerdict.overCeiling:
    case VideoDurationVerdict.unknown:
      return false;
  }
}

/// The duration to send to the media service, in whole milliseconds, or null
/// when the video may not be published.
///
/// Rounded up so a 12.0004 s clip is never reported shorter than it is, and
/// never below 1 ms (the service rejects 0).
int? publishableDurationMillis(
  Duration? duration, {
  Duration cap = defaultVideoCap,
  bool allowLonger = false,
}) {
  final verdict = assessVideoDuration(duration, cap: cap);
  if (!mayPublishVideo(verdict, allowLonger: allowLonger)) {
    return null;
  }
  final micros = duration!.inMicroseconds;
  final millis = (micros + 999) ~/ 1000;
  return millis < 1 ? 1 : millis;
}
