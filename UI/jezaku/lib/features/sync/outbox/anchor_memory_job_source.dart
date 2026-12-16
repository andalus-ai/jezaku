import 'dart:typed_data';

import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/sync/outbox/frame_publish_job_mapper.dart';
import 'package:jejaku/features/sync/outbox/frame_publisher.dart';

/// Builds the data to send for a waiting frame from the frames stored on this
/// device, always from their current state: a frame edited while it waited is
/// sent as it is now, and a deleted one is not sent at all.
class AnchorMemoryJobSource implements FramePublishJobSource {
  const AnchorMemoryJobSource({
    required List<AnchorMemory> Function() memories,
    required Uint8List? Function(String mediaId) mediaBytes,
    this.publishVideos = false,
    bool Function()? allowLongerVideos,
    Uint8List? Function(AnchorMemory memory)? posterBytes,
  })  : _memories = memories,
        _mediaBytes = mediaBytes,
        _allowLongerVideos = allowLongerVideos,
        _posterBytes = posterBytes;

  final List<AnchorMemory> Function() _memories;
  final Uint8List? Function(String mediaId) _mediaBytes;

  /// Whether the person allows videos longer than the default cap. Read at
  /// send time; when absent, nobody has, so the cap applies.
  final bool Function()? _allowLongerVideos;

  /// Whether recordings are sent as videos. Off until other people's apps can
  /// show a published video (the service still answers with the video's own
  /// file as its thumbnail).
  final bool publishVideos;

  /// A still frame for a recording. Until something produces one (it needs
  /// the platform's video decoder), recordings are held back, never sent
  /// without a cover.
  final Uint8List? Function(AnchorMemory memory)? _posterBytes;

  @override
  FramePublishJob? jobFor(String memoryId, {required String ownerId}) {
    for (final memory in _memories()) {
      if (memory.id != memoryId) {
        continue;
      }
      final mediaId = memory.mediaAttachment?.mediaId?.trim();
      return FramePublishJobMapper.fromMemory(
        memory,
        ownerId: ownerId,
        storedBytes:
            mediaId == null || mediaId.isEmpty ? null : _mediaBytes(mediaId),
        allowLongerVideos: _allowLongerVideos?.call() ?? false,
        publishVideos: publishVideos,
        posterBytes: _posterBytes?.call(memory),
      );
    }
    return null;
  }
}
