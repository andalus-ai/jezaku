import 'dart:typed_data';

import 'package:jejaku/features/frame_styles/models/frame_look.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/remote_frames/models/remote_frame.dart';

/// Turns a frame from the memory service into the [AnchorMemory] the AR
/// viewer already knows how to draw.
///
/// The result is a view of someone else's frame: it carries the owner's id and
/// the service's audience, so the same visibility rules apply to it as to any
/// frame. It is never written to local storage or queued for upload.
class RemoteFrameMapper {
  const RemoteFrameMapper._();

  static AnchorMemory toAnchorMemory(
    RemoteFrame frame, {
    Uint8List? thumbnailBytes,
    DateTime? now,
  }) {
    final caption = frame.caption.trim();
    return AnchorMemory(
      id: frame.id,
      title: caption.isEmpty ? 'Frame' : caption,
      caption: caption,
      distanceLabel: _distanceLabel(frame.distanceMeters),
      capturedAgo: _agoLabel(frame.capturedAt, now ?? DateTime.now()),
      locationLabel: unnamedPlaceLabel,
      latitude: frame.latitude,
      longitude: frame.longitude,
      reactions: 0,
      capturedAt: frame.capturedAt,
      captureMetadata: AnchorCaptureMetadata(
        // A frame without a height is stored as 0 with no accuracy, which the
        // vertical placement policy reads as "height unknown" (placed at the
        // viewer's level), not as sea level.
        altitudeMeters: frame.altitudeMeters ?? 0,
        altitudeAccuracyMeters:
            frame.altitudeMeters == null ? null : frame.altitudeAccuracyMeters,
        headingDegrees: frame.headingDegrees ?? 0,
        pitchDegrees: 0,
        rollDegrees: 0,
        gpsAccuracyMeters: 0,
        anchorType: 'remote',
        captureSource: 'remote',
      ),
      // A published video still shows as its cover photo everywhere a photo
      // does; the flag only tells the card it can stream the video on tap.
      mediaAttachment: AnchorMediaAttachment(
        type: AnchorMediaType.cameraPhoto,
        mediaId: frame.mediaId,
        bytes: thumbnailBytes,
        isRemoteVideo: _playable(frame),
        duration: _playable(frame) && frame.mediaDurationMillis != null
            ? Duration(milliseconds: frame.mediaDurationMillis!)
            : null,
      ),
      moderationStatus: _moderation(frame.moderationStatus),
      audience: frame.audience,
      ownerId: frame.ownerId,
      // The author's look. An id this build does not know renders as the
      // classic look (frameLookById); the colour override is not synced.
      frameLookId: frame.frameStyle ?? defaultFrameLookId,
    );
  }

  /// A video can be streamed only when it is approved and has a media id.
  static bool _playable(RemoteFrame frame) {
    return frame.isVideo &&
        frame.mediaId != null &&
        _moderation(frame.moderationStatus) == AnchorModerationStatus.approved;
  }

  /// Only an explicit "approved" is shown. Missing or unknown values hide the
  /// frame, so a state this build does not understand fails closed.
  static AnchorModerationStatus _moderation(String? value) {
    return switch (value?.toLowerCase()) {
      'approved' => AnchorModerationStatus.approved,
      'flagged' => AnchorModerationStatus.flagged,
      _ => AnchorModerationStatus.hidden,
    };
  }

  static String _distanceLabel(double? meters) {
    if (meters == null) {
      return 'Nearby';
    }
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(1)} km';
    }
    return '${meters.round()} m';
  }

  static String _agoLabel(DateTime? at, DateTime now) {
    if (at == null) {
      return 'Earlier';
    }
    final age = now.difference(at);
    if (age.inMinutes < 1) {
      return 'Just now';
    }
    if (age.inHours < 1) {
      return '${age.inMinutes} min ago';
    }
    if (age.inDays < 1) {
      return '${age.inHours} h ago';
    }
    return '${age.inDays} d ago';
  }
}
