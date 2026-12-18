import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/models/frame_audience.dart';
import 'package:jejaku/features/remote_frames/models/remote_frame.dart';
import 'package:jejaku/features/remote_frames/services/remote_frame_mapper.dart';

RemoteFrame _frame({
  String? contentType = 'video/mp4',
  int? durationMillis = 12000,
  String? mediaId = 'media-1',
  String? moderation = 'approved',
}) {
  return RemoteFrame(
    id: 'f-1',
    ownerId: 'u-2',
    latitude: -6.9,
    longitude: 107.6,
    audience: FrameAudience.public,
    distanceMeters: 8,
    mediaId: mediaId,
    moderationStatus: moderation,
    thumbnailUrl: 'https://cdn.test/cover.jpg',
    mediaContentType: contentType,
    mediaDurationMillis: durationMillis,
  );
}

void main() {
  group('a published video on the map', () {
    test('shows as its cover photo and can be streamed', () {
      final cover = Uint8List.fromList([1, 2, 3]);

      final anchor = RemoteFrameMapper.toAnchorMemory(
        _frame(),
        thumbnailBytes: cover,
      );
      final attachment = anchor.mediaAttachment!;

      expect(attachment.type, AnchorMediaType.cameraPhoto,
          reason: 'everything that draws a photo keeps drawing the cover');
      expect(attachment.bytes, cover);
      expect(attachment.isRemoteVideo, isTrue);
      expect(attachment.duration, const Duration(seconds: 12));
      expect(attachment.mediaId, 'media-1');
      expect(attachment.hasFile, isFalse);
    });

    test('a photo is not marked as a video', () {
      final attachment = RemoteFrameMapper.toAnchorMemory(
        _frame(contentType: 'image/jpeg', durationMillis: null),
      ).mediaAttachment!;

      expect(attachment.isRemoteVideo, isFalse);
      expect(attachment.duration, isNull);
    });

    test('a frame whose kind is unknown stays a photo', () {
      final attachment = RemoteFrameMapper.toAnchorMemory(
        _frame(contentType: null, durationMillis: null),
      ).mediaAttachment!;

      expect(attachment.isRemoteVideo, isFalse);
    });

    test('a video that is not approved cannot be streamed', () {
      for (final moderation in <String?>['flagged', 'rejected', 'new', null]) {
        final attachment = RemoteFrameMapper.toAnchorMemory(
          _frame(moderation: moderation),
        ).mediaAttachment!;

        expect(attachment.isRemoteVideo, isFalse, reason: '$moderation');
      }
    });

    test('a video without a media id cannot be streamed', () {
      final attachment = RemoteFrameMapper.toAnchorMemory(
        _frame(mediaId: null),
      ).mediaAttachment!;

      expect(attachment.isRemoteVideo, isFalse);
    });

    test('a video of unknown length can still be streamed', () {
      final attachment = RemoteFrameMapper.toAnchorMemory(
        _frame(durationMillis: null),
      ).mediaAttachment!;

      expect(attachment.isRemoteVideo, isTrue);
      expect(attachment.duration, isNull);
    });
  });
}
