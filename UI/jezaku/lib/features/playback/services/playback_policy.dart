/// Why a player is not allowed to start or continue on its own.
enum PlaybackBlock {
  /// The frame is not visible by the frame visibility rules.
  notVisible,

  /// The app is in the background or the AR session is paused.
  appInBackground,

  /// No decoder slot is free (see `PlaybackBudget`).
  noDecoderSlot,

  /// Another frame has the user's focus.
  notFocused,

  /// The user asked for less motion.
  reducedMotion,

  /// The user turned autoplay off.
  autoplayDisabled,

  /// AR tracking is lost or unstable.
  trackingUnstable,

  /// The device is in battery saver or thermally throttled.
  lowPower,
}

/// Everything the policy looks at. Plain values, so tests can build any case.
class PlaybackContext {
  const PlaybackContext({
    required this.isVisible,
    required this.isFocused,
    this.reducedMotion = false,
    this.autoplayEnabled = true,
    this.appInForeground = true,
    this.trackingStable = true,
    this.lowPower = false,
    this.hasDecoderSlot = true,
  });

  /// The frame passes the visibility rules and is on screen.
  final bool isVisible;

  /// The frame is the one the user is looking at or has selected.
  final bool isFocused;

  final bool reducedMotion;
  final bool autoplayEnabled;
  final bool appInForeground;
  final bool trackingStable;
  final bool lowPower;

  /// This player already holds a decoder slot or one is free.
  final bool hasDecoderSlot;
}

/// What a player may do right now.
class PlaybackDecision {
  const PlaybackDecision({
    required this.canStart,
    required this.canContinue,
    required this.canAutoplay,
    required this.blocks,
  });

  /// The user may press play. Reduced motion and autoplay settings do not
  /// stop an explicit press.
  final bool canStart;

  /// A player that is already playing may keep playing. False means pause it.
  final bool canContinue;

  /// The player may start by itself, muted, without a press.
  final bool canAutoplay;

  /// Every reason the player is held back from autoplay, for diagnostics and
  /// tests. Empty when [canAutoplay] is true.
  final Set<PlaybackBlock> blocks;
}

/// Decides what may play. Pure: no Flutter, no plugins, no clock.
///
/// Frame visibility stays decided only by the rules in
/// `lib/features/ar_viewer/visibility/`; this policy only ever takes the
/// outcome as input and can only make playback stricter, never wider.
PlaybackDecision decidePlayback(PlaybackContext context) {
  final blocks = <PlaybackBlock>{
    if (!context.isVisible) PlaybackBlock.notVisible,
    if (!context.appInForeground) PlaybackBlock.appInBackground,
    if (!context.hasDecoderSlot) PlaybackBlock.noDecoderSlot,
    if (!context.isFocused) PlaybackBlock.notFocused,
    if (context.reducedMotion) PlaybackBlock.reducedMotion,
    if (!context.autoplayEnabled) PlaybackBlock.autoplayDisabled,
    if (!context.trackingStable) PlaybackBlock.trackingUnstable,
    if (context.lowPower) PlaybackBlock.lowPower,
  };

  const hardBlocks = {
    PlaybackBlock.notVisible,
    PlaybackBlock.appInBackground,
    PlaybackBlock.noDecoderSlot,
  };
  final canStart = !blocks.any(hardBlocks.contains);
  final canContinue = canStart && context.trackingStable;

  return PlaybackDecision(
    canStart: canStart,
    canContinue: canContinue,
    canAutoplay: blocks.isEmpty,
    blocks: Set<PlaybackBlock>.unmodifiable(blocks),
  );
}
