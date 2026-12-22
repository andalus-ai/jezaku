import 'dart:typed_data';

import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/publish/services/video_duration_policy.dart';
import 'package:jejaku/features/sync/outbox/frame_publisher.dart';

/// Turns a frame stored on this device into what the memory service expects.
abstract final class FramePublishJobMapper {
  /// [storedBytes] are the photo's bytes from the device's media store, for a
  /// frame whose own attachment no longer carries them.
  ///
  /// [allowLongerVideos] is the person's opt-in to videos longer than the
  /// default cap; [posterBytes] are a still from the recording (null while
  /// none can be made, which holds the recording back). [publishVideos] false
  /// keeps every recording on the device.
  static FramePublishJob fromMemory(
    AnchorMemory memory, {
    required String ownerId,
    Uint8List? storedBytes,
    bool allowLongerVideos = false,
    Uint8List? posterBytes,
    bool publishVideos = true,
  }) {
    final meta = memory.captureMetadata;
    final recording = publishVideos
        ? videoOf(
            memory,
            allowLongerVideos: allowLongerVideos,
            posterBytes: posterBytes ?? storedBytes,
          )
        : _videoSwitchedOff(memory);
    // Others see the frame where the owner moved it to.
    final position = memory.placementOffset.applyTo(
      latitude: memory.latitude,
      longitude: memory.longitude,
    );
    return FramePublishJob(
      memoryId: memory.id,
      ownerId: ownerId,
      visibility: memory.audience.wireName,
      // The service only knows geo, visual and hybrid. A frame hung in AR is
      // anchored by position and by what the camera saw.
      anchorType: memory.hasArExperience ? 'hybrid' : 'geo',
      latitude: position.latitude,
      longitude: position.longitude,
      frameStyle: memory.frameLookId,
      capturedAt: (memory.capturedAt ?? DateTime.now()).toUtc(),
      photo: photoOf(memory, storedBytes: storedBytes),
      video: recording.video,
      videoRefusal: recording.refusal,
      caption: memory.caption,
      altitudeMeters: memory.placementOffset.raiseAltitude(meta.altitudeMeters),
      headingDegrees: _heading(meta.headingDegrees),
      pitchDegrees: _within(meta.pitchDegrees, -90, 90),
      rollDegrees: _within(meta.rollDegrees, -180, 180),
      // The service rejects an accuracy outside 0.1 m - 10 km (0 included), so
      // such a value is left out instead of failing the whole frame.
      gpsAccuracyMeters: _within(meta.gpsAccuracyMeters, 0.1, 10000),
      // Same limits as the service (0.1 m - 10 km, 0 - 360 degrees); a value
      // outside them is left out instead of failing the whole frame.
      altitudeAccuracyMeters:
          _withinOrNull(meta.altitudeAccuracyMeters, 0.1, 10000),
      headingSpreadDegrees: _withinOrNull(meta.headingSpreadDegrees, 0, 360),
    );
  }

  /// The frame's photo, or null when it has none the media service accepts.
  ///
  /// The attachment's own bytes win; [storedBytes] fill in when it has none
  /// (frames loaded from disk keep their photo in the media store).
  static FramePhoto? photoOf(AnchorMemory memory, {Uint8List? storedBytes}) {
    final attachment = memory.mediaAttachment;
    final own = attachment?.bytes;
    final bytes = own != null && own.isNotEmpty ? own : storedBytes;
    if (attachment == null || bytes == null || bytes.isEmpty) {
      return null;
    }
    if (attachment.type == AnchorMediaType.arRecording ||
        attachment.type == AnchorMediaType.arModel) {
      return null;
    }
    final contentType = sniffImageContentType(bytes);
    if (contentType == null) {
      return null;
    }
    return FramePhoto(
      bytes: bytes,
      fileName: '${memory.id}.${_extensionOf(contentType)}',
      contentType: contentType,
    );
  }

  static ({FrameVideo? video, VideoPublishRefusal? refusal}) _videoSwitchedOff(
    AnchorMemory memory,
  ) {
    final isRecording =
        memory.mediaAttachment?.type == AnchorMediaType.arRecording;
    return (
      video: null,
      refusal: isRecording ? VideoPublishRefusal.notEnabled : null,
    );
  }

  /// Decides whether the frame's recording may be sent as a video.
  ///
  /// A frame without a local recording gives neither a video nor a refusal.
  static ({FrameVideo? video, VideoPublishRefusal? refusal}) videoOf(
    AnchorMemory memory, {
    bool allowLongerVideos = false,
    Uint8List? posterBytes,
  }) {
    const none = (video: null, refusal: null);
    final attachment = memory.mediaAttachment;
    if (attachment == null || attachment.type != AnchorMediaType.arRecording) {
      return none;
    }
    ({FrameVideo? video, VideoPublishRefusal? refusal}) refuse(
      VideoPublishRefusal reason,
    ) =>
        (video: null, refusal: reason);

    final path = attachment.filePath?.trim() ?? '';
    final format = attachment.outputFormat?.trim().toLowerCase();
    // The native recorders write MP4. A different declared format is refused;
    // an undeclared one is checked by the file's own header when it is read.
    final declaredOther =
        format != null && format.isNotEmpty && format != 'mp4';
    if (path.isEmpty || declaredOther) {
      return refuse(VideoPublishRefusal.notAVideoFile);
    }
    final verdict = assessVideoDuration(attachment.duration);
    if (verdict == VideoDurationVerdict.overCeiling) {
      return refuse(VideoPublishRefusal.overCeiling);
    }
    if (!mayPublishVideo(verdict, allowLonger: allowLongerVideos)) {
      return refuse(
        verdict == VideoDurationVerdict.overCap
            ? VideoPublishRefusal.tooLong
            : VideoPublishRefusal.unknownLength,
      );
    }
    final millis = publishableDurationMillis(
      attachment.duration,
      allowLonger: allowLongerVideos,
    );
    if (millis == null) {
      return refuse(VideoPublishRefusal.unknownLength);
    }
    // The cover is the recording attachment's own bytes unless one is given.
    final cover = posterBytes != null && posterBytes.isNotEmpty
        ? posterBytes
        : attachment.bytes;
    if (cover == null || cover.isEmpty) {
      return refuse(VideoPublishRefusal.noPoster);
    }
    final posterType = sniffImageContentType(cover);
    if (posterType == null) {
      return refuse(VideoPublishRefusal.noPoster);
    }
    return (
      video: FrameVideo(
        filePath: path,
        fileName: '${memory.id}.mp4',
        durationMillis: millis,
        poster: FramePhoto(
          bytes: cover,
          fileName: '${memory.id}-poster.${_extensionOf(posterType)}',
          contentType: posterType,
        ),
      ),
      refusal: null,
    );
  }

  /// The image type named by the file's first bytes, or null when it is not a
  /// type the media service accepts.
  static String? sniffImageContentType(Uint8List bytes) {
    bool starts(List<int> prefix, {int at = 0}) {
      if (bytes.length < at + prefix.length) {
        return false;
      }
      for (var i = 0; i < prefix.length; i++) {
        if (bytes[at + i] != prefix[i]) {
          return false;
        }
      }
      return true;
    }

    if (starts(const [0xFF, 0xD8, 0xFF])) {
      return 'image/jpeg';
    }
    if (starts(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return 'image/png';
    }
    // RIFF....WEBP
    if (starts(const [0x52, 0x49, 0x46, 0x46]) &&
        starts(const [0x57, 0x45, 0x42, 0x50], at: 8)) {
      return 'image/webp';
    }
    // ....ftypheic / heix / mif1 (HEIF family)
    if (starts(const [0x66, 0x74, 0x79, 0x70], at: 4) &&
        (starts(const [0x68, 0x65, 0x69], at: 8) ||
            starts(const [0x6D, 0x69, 0x66, 0x31], at: 8))) {
      return 'image/heic';
    }
    return null;
  }

  static String _extensionOf(String contentType) => switch (contentType) {
        'image/png' => 'png',
        'image/webp' => 'webp',
        'image/heic' => 'heic',
        _ => 'jpg',
      };

  static double _heading(double degrees) {
    if (!degrees.isFinite) {
      return 0;
    }
    final wrapped = degrees % 360;
    return wrapped < 0 ? wrapped + 360 : wrapped;
  }

  static double? _withinOrNull(double? value, double min, double max) {
    return value == null ? null : _within(value, min, max);
  }

  static double? _within(double value, double min, double max) {
    if (!value.isFinite || value < min || value > max) {
      return null;
    }
    return value;
  }
}
