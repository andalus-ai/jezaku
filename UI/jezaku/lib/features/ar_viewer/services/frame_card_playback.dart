import 'package:jejaku/features/ar_objects/models/spatial_action.dart';
import 'package:jejaku/features/ar_objects/models/spatial_object_type.dart';
import 'package:jejaku/features/ar_objects/services/spatial_interaction_dispatcher.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/playback/services/playback_policy.dart';
import 'package:jezaku_ar/jezaku_ar.dart' show JejakuPlacementQuality;

/// Whether a frame's card can play a video: an AR recording that has a local
/// file, or an approved video someone published (streamed on tap).
bool frameHasPlayableRecording(AnchorMemory memory) {
  final attachment = memory.mediaAttachment;
  if (attachment == null) {
    return false;
  }
  return attachment.isRemoteVideo ||
      (attachment.type == AnchorMediaType.arRecording && attachment.hasFile);
}

/// Whether the card's video is a published one that has to be streamed.
bool frameVideoIsRemote(AnchorMemory memory) {
  final attachment = memory.mediaAttachment;
  return attachment != null && attachment.isRemoteVideo && !attachment.hasFile;
}

/// What a tap on a floating frame card does.
enum FrameTapResult {
  /// Focus the frame, as before.
  focus,

  /// Start, pause or resume the card's video.
  togglePlayback,

  /// The tap was a repeat of one just handled: do nothing.
  none,
}

/// Decides a tap on a frame card through the object interaction rules.
///
/// An unfocused frame, or a frame with nothing to play, keeps the old
/// behaviour (focus). A focused frame with a recording turns a tap into
/// "activate", which the frame type maps to playing its media.
FrameTapResult resolveFrameTap({
  required AnchorMemory memory,
  required bool isFocused,
  required SpatialInteractionDispatcher dispatcher,
}) {
  if (!isFocused || !frameHasPlayableRecording(memory)) {
    return FrameTapResult.focus;
  }
  final outcome = dispatcher.dispatch(
    SpatialInteractionEvent(
      objectId: memory.id,
      intent: SpatialIntent.activate,
    ),
    const InteractionContext(isVisible: true),
  );
  if (outcome.isHandled && outcome.action is PlayMediaAction) {
    return FrameTapResult.togglePlayback;
  }
  if (outcome.reason == InteractionReason.duplicate) {
    return FrameTapResult.none;
  }
  return FrameTapResult.focus;
}

/// Whether a card should start its recording by itself right now.
///
/// Only a focused card that can play, has no player yet (a person who paused
/// stays paused) and whose context allows autoplay: the setting is on, no
/// reduced-motion preference, tracking steady, app in the foreground.
bool shouldAutoplayFrameCard({
  required bool canPlayRecording,
  required bool isFocused,
  required bool hasPlayer,
  required PlaybackDecision decision,
}) {
  return canPlayRecording && isFocused && !hasPlayer && decision.canAutoplay;
}

/// The playback context of a floating frame card.
///
/// [autoplayEnabled] is the person's opt-in setting (off unless they turned
/// it on); a tap is always an explicit start and ignores it.
/// Placement the app rates `unreliable` counts as unstable tracking: a
/// running video pauses rather than playing on a card that is drifting.
PlaybackContext frameCardPlaybackContext({
  required bool isFocused,
  required JejakuPlacementQuality quality,
  required bool appInForeground,
  required bool reducedMotion,
  bool autoplayEnabled = false,
}) {
  return PlaybackContext(
    isVisible: true,
    isFocused: isFocused,
    reducedMotion: reducedMotion,
    autoplayEnabled: autoplayEnabled,
    appInForeground: appInForeground,
    trackingStable: quality != JejakuPlacementQuality.unreliable,
  );
}
