import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/ar_objects/services/builtin_spatial_types.dart';
import 'package:jejaku/features/ar_objects/services/spatial_interaction_dispatcher.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_anchor_bubble_presentation.dart';
import 'package:jejaku/features/ar_viewer/services/frame_card_playback.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_anchor_media_plane.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_anchor_status_chip.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/services/playback_policy.dart';
import 'package:jejaku/features/playback/services/video_playback_controller.dart';
import 'package:jejaku/features/playback/states/playback_providers.dart';
import 'package:jejaku/features/remote_frames/states/memory_api_provider.dart';
import 'package:jejaku/features/settings/states/settings_providers.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// A frame floating in the AR view: its media plane (when it has media or
/// belongs to a wall) above a status chip.
///
/// Tapping an unfocused frame focuses it. Tapping a focused frame that has a
/// local recording plays or pauses the recording inside the card; the tap is
/// decided by the object interaction rules (`ar_objects`) and the playback
/// policy (`playback`). At most the focused card owns a player: it is
/// released when focus moves away, the app leaves the foreground, or the
/// card goes away.
class ARAnchorBubble extends ConsumerStatefulWidget {
  const ARAnchorBubble({
    super.key,
    required this.anchor,
    required this.isFocused,
    required this.stopNumber,
    required this.wallTitles,
    required this.onTap,
  });

  final ARMemoryProjection anchor;
  final bool isFocused;
  final int? stopNumber;
  final List<String> wallTitles;
  final VoidCallback onTap;

  @override
  ConsumerState<ARAnchorBubble> createState() => _ARAnchorBubbleState();
}

class _ARAnchorBubbleState extends ConsumerState<ARAnchorBubble>
    with WidgetsBindingObserver {
  final SpatialInteractionDispatcher _dispatcher =
      SpatialInteractionDispatcher(
    type: frameType,
    profile: defaultProfileFor(frameType),
  );

  VideoPlaybackController? _player;
  bool _inForeground = true;

  bool get _canPlay => frameHasPlayableRecording(widget.anchor.memory);

  /// Streaming someone's video costs data, so only a tap starts it: autoplay
  /// is for recordings already on this device.
  bool get _canAutoplay =>
      _canPlay && !frameVideoIsRemote(widget.anchor.memory);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleAutoplay();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inForeground = state == AppLifecycleState.resumed;
    if (!_inForeground) {
      _player?.pause();
    }
  }

  @override
  void didUpdateWidget(ARAnchorBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    final lostFocus = oldWidget.isFocused && !widget.isFocused;
    final gainedFocus = !oldWidget.isFocused && widget.isFocused;
    final otherFile = oldWidget.anchor.memory.mediaAttachment?.filePath !=
        widget.anchor.memory.mediaAttachment?.filePath;
    if (lostFocus || otherFile) {
      _releasePlayer();
    } else if (_player != null && !_decision().canContinue) {
      // Placement turned unreliable while playing: pause, do not drop it.
      _player!.pause();
    }
    if (gainedFocus || otherFile) {
      _scheduleAutoplay();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _player?.dispose();
    super.dispose();
  }

  void _releasePlayer() {
    final player = _player;
    if (player == null) {
      return;
    }
    _player = null;
    // Dispose after this frame: a ValueListenableBuilder may still be
    // listening to it during the current build.
    WidgetsBinding.instance.addPostFrameCallback((_) => player.dispose());
  }

  PlaybackDecision _decision() {
    return decidePlayback(
      frameCardPlaybackContext(
        isFocused: widget.isFocused,
        quality: widget.anchor.projection.quality,
        appInForeground: _inForeground,
        reducedMotion: MediaQuery.disableAnimationsOf(context),
        autoplayEnabled: ref.read(appSettingsProvider).autoplayVideos,
      ),
    );
  }

  /// Starts the recording by itself when the person opted in and the policy
  /// allows it. Runs after the frame so it never changes state mid-build.
  void _scheduleAutoplay() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final start = shouldAutoplayFrameCard(
        canPlayRecording: _canAutoplay,
        isFocused: widget.isFocused,
        hasPlayer: _player != null,
        decision: _decision(),
      );
      if (start) {
        _startPlayer();
      }
    });
  }

  void _handleTap() {
    switch (resolveFrameTap(
      memory: widget.anchor.memory,
      isFocused: widget.isFocused,
      dispatcher: _dispatcher,
    )) {
      case FrameTapResult.focus:
        widget.onTap();
      case FrameTapResult.togglePlayback:
        _togglePlayback();
      case FrameTapResult.none:
        break;
    }
  }

  void _togglePlayback() {
    final player = _player;
    if (player != null && player.value.canPause) {
      player.pause();
      return;
    }
    if (player != null && player.value.phase == PlaybackPhase.failed) {
      player.retry();
      return;
    }
    if (!_decision().canStart) {
      return;
    }
    if (player == null) {
      _startPlayer();
    } else {
      player.play();
    }
  }

  void _startPlayer() {
    final memory = widget.anchor.memory;
    final attachment = memory.mediaAttachment;
    final created = frameVideoIsRemote(memory)
        ? VideoPlaybackController.remote(
            slotId: memory.id,
            resolve: () => ref.read(remoteVideoSourceProvider)(memory.id),
            createPort: ref.read(videoPlayerPortFactoryProvider),
            budget: ref.read(playbackBudgetProvider),
          )
        : VideoPlaybackController(
            path: attachment!.filePath!,
            slotId: memory.id,
            createPort: ref.read(videoPlayerPortFactoryProvider),
            probe: ref.read(videoFileProbeProvider),
            budget: ref.read(playbackBudgetProvider),
          );
    setState(() => _player = created);
    created.play();
  }

  @override
  Widget build(BuildContext context) {
    final anchor = widget.anchor;
    final memory = anchor.memory;
    final resolvedMedia = ref.watch(anchorResolvedMediaProvider(memory));
    final qualityColor = anchorBubbleQualityColor(anchor);
    final stopNumber = widget.stopNumber;
    final showMediaPlane = anchorShowsMediaPlane(memory, widget.wallTitles);
    final semanticDetails = anchorBubbleSemanticLabel(
      anchor,
      isFocused: widget.isFocused,
      stopNumber: stopNumber,
    );
    final l10n = context.l10n;
    final canPlayNow = _canPlay && widget.isFocused;
    ref.listen<bool>(
      appSettingsProvider.select((settings) => settings.autoplayVideos),
      (previous, next) {
        if (next) {
          _scheduleAutoplay();
        }
      },
    );

    return Semantics(
      button: true,
      excludeSemantics: true,
      label: semanticDetails,
      hint: canPlayNow
          ? l10n.frameCardHintPlay
          : 'Double tap to focus this anchor',
      onTap: _handleTap,
      customSemanticsActions: {
        if (canPlayNow)
          CustomSemanticsAction(
            label: (_player?.value.canPause ?? false)
                ? l10n.playbackPause
                : l10n.playbackPlay,
          ): _togglePlayback,
      },
      child: GestureDetector(
        key: ValueKey('ar_anchor_bubble_${memory.id}'),
        onTap: _handleTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showMediaPlane) ...[
              RepaintBoundary(
                key: ValueKey('ar_anchor_media_boundary_${memory.id}'),
                child: _mediaPlane(resolvedMedia, qualityColor),
              ),
              const SizedBox(height: 6),
            ],
            ARAnchorStatusChip(
              anchor: anchor,
              isFocused: widget.isFocused,
              stopNumber: stopNumber,
              qualityColor: qualityColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _mediaPlane(AnchorResolvedMedia? resolvedMedia, Color qualityColor) {
    final player = _player;
    Widget plane(PlaybackState? state) {
      final showVideo = player != null &&
          player.hasView &&
          state != null &&
          state.phase != PlaybackPhase.failed &&
          state.phase != PlaybackPhase.unsupported;
      return ARAnchorMediaPlane(
        anchor: widget.anchor,
        resolvedMedia: resolvedMedia,
        wallTitles: widget.wallTitles,
        isFocused: widget.isFocused,
        qualityColor: qualityColor,
        canPlay: _canPlay,
        playback: state,
        video: showVideo
            ? Center(
                child: AspectRatio(
                  aspectRatio: player.aspectRatio,
                  child: player.buildView(context),
                ),
              )
            : null,
      );
    }

    if (player == null) {
      return plane(null);
    }
    return ValueListenableBuilder<PlaybackState>(
      valueListenable: player,
      builder: (context, state, _) => plane(state),
    );
  }
}
