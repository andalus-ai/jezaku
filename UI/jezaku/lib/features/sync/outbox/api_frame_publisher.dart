import 'dart:io';
import 'dart:typed_data';

import 'package:jejaku/features/playback/services/video_file_check.dart';
import 'package:jejaku/features/remote_frames/services/memory_api.dart';
import 'package:jejaku/features/sync/outbox/frame_publisher.dart';
import 'package:jejaku/features/sync/outbox/media_api.dart';

/// [FramePublisher] backed by the media and memory services.
class ApiFramePublisher implements FramePublisher {
  const ApiFramePublisher({
    required MediaApi mediaApi,
    required MemoryApi memoryApi,
    VideoFileProbe videoProbe = const IoVideoFileProbe(),
    Future<Uint8List> Function(String path) readFile = _readFromDisk,
  })  : _media = mediaApi,
        _memory = memoryApi,
        _probe = videoProbe,
        _readFile = readFile;

  final MediaApi _media;
  final MemoryApi _memory;
  final VideoFileProbe _probe;
  final Future<Uint8List> Function(String path) _readFile;

  static Future<Uint8List> _readFromDisk(String path) => File(path).readAsBytes();

  @override
  Future<String> uploadPhoto(
    FramePhoto photo, {
    required String ownerId,
  }) async {
    final slot = await _media.createUpload(
      ownerId: ownerId,
      fileName: photo.fileName,
      contentType: photo.contentType,
      byteSize: photo.bytes.length,
    );
    await _media.putBytes(slot, photo.bytes, contentType: photo.contentType);
    return _media.complete(
      slot: slot,
      ownerId: ownerId,
      byteSize: photo.bytes.length,
    );
  }

  @override
  Future<String> uploadVideo(
    FrameVideo video, {
    required String ownerId,
  }) async {
    // The file is checked before anything is uploaded, so a recording that is
    // gone does not leave an orphan poster on the service.
    if (await checkVideoFile(video.filePath, probe: _probe) !=
        VideoFileVerdict.ok) {
      throw FrameVideoUnreadable(video.filePath);
    }
    final Uint8List bytes;
    try {
      bytes = await _readFile(video.filePath);
    } on FileSystemException {
      throw FrameVideoUnreadable(video.filePath);
    }
    if (bytes.isEmpty) {
      throw FrameVideoUnreadable(video.filePath);
    }
    final posterId = await uploadPhoto(video.poster, ownerId: ownerId);
    final slot = await _media.createUpload(
      ownerId: ownerId,
      fileName: video.fileName,
      contentType: video.contentType,
      byteSize: bytes.length,
      purpose: 'anchor_media',
      durationMillis: video.durationMillis,
      posterMediaId: posterId,
    );
    await _media.putBytes(slot, bytes, contentType: video.contentType);
    return _media.complete(
      slot: slot,
      ownerId: ownerId,
      byteSize: bytes.length,
    );
  }

  @override
  Future<MediaReview> reviewOf(String mediaId) => _media.review(mediaId);

  @override
  Future<String> createFrame(
    FramePublishJob job, {
    required String mediaId,
  }) {
    return _memory.create(job, mediaId: mediaId);
  }
}
