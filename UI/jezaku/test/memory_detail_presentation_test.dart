import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/presentation/memory_detail_presentation.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';

void main() {
  group('findMemoryById', () {
    test('returns the matching memory or null', () {
      final a = _memory('a');
      final b = _memory('b');

      expect(findMemoryById([a, b], 'b'), same(b));
      expect(findMemoryById([a, b], 'missing'), isNull);
      expect(findMemoryById(const [], 'a'), isNull);
    });
  });

  group('memorySyncIcon', () {
    test('picks one icon per sync state', () {
      expect(
        memorySyncIcon(_memory('a')),
        Icons.cloud_done,
      );
      expect(
        memorySyncIcon(
          _memory(
            'a',
            syncStatus: AnchorSyncStatus.queued,
            syncReason: AnchorSyncReason.metadataUpdate,
          ),
        ),
        Icons.edit_note,
      );
      expect(
        memorySyncIcon(
          _memory(
            'a',
            syncStatus: AnchorSyncStatus.failed,
            syncReason: AnchorSyncReason.newCapture,
          ),
        ),
        Icons.cloud_off_outlined,
      );
      expect(
        memorySyncIcon(
          _memory(
            'a',
            syncStatus: AnchorSyncStatus.queued,
            syncReason: AnchorSyncReason.newCapture,
          ),
        ),
        Icons.cloud_upload_outlined,
      );
    });
  });

  group('moderationTimelineLabel', () {
    test('shows only the status when nobody reported the memory', () {
      expect(moderationTimelineLabel(_memory('a')), 'Approved');
    });

    test('adds the report count, and the reason when there is one', () {
      expect(
        moderationTimelineLabel(
          _memory(
            'a',
            moderationStatus: AnchorModerationStatus.flagged,
            reportCount: 2,
          ),
        ),
        'Flagged for review - 2 reports',
      );
      expect(
        moderationTimelineLabel(
          _memory(
            'a',
            moderationStatus: AnchorModerationStatus.flagged,
            reportCount: 1,
            reportReason: '  Privacy concern ',
          ),
        ),
        'Flagged for review - 1 report - Privacy concern',
      );
    });

    test('ignores a blank reason', () {
      expect(
        moderationTimelineLabel(
          _memory('a', reportCount: 1, reportReason: '   '),
        ),
        'Approved - 1 report',
      );
    });
  });

  group('media labels', () {
    test('format stored byte lengths', () {
      expect(formatMediaByteLength(812), '812 B stored');
      expect(formatMediaByteLength(1024), '1.0 KB stored');
      expect(formatMediaByteLength(3481), '3.4 KB stored');
      expect(formatMediaByteLength(1024 * 1024), '1.0 MB stored');
      expect(formatMediaByteLength(5 * 1024 * 1024 ~/ 2), '2.5 MB stored');
    });

    test('describe the attachment before it is resolved', () {
      expect(
        mediaAttachmentAvailabilityLabel(
          AnchorMediaAttachment(
            type: AnchorMediaType.arSnapshot,
            bytes: Uint8List.fromList([1]),
          ),
        ),
        'Preview attached',
      );
      expect(
        mediaAttachmentAvailabilityLabel(
          const AnchorMediaAttachment(
            type: AnchorMediaType.arSnapshot,
            mediaId: 'media_1',
          ),
        ),
        'Preview cache missing',
      );
      expect(
        mediaAttachmentAvailabilityLabel(
          const AnchorMediaAttachment(type: AnchorMediaType.arSnapshot),
        ),
        'Media pending',
      );
    });

    test('use the neutral icon when media is not resolved yet', () {
      expect(mediaAvailabilityIcon(null), Icons.info_outline);
    });
  });

  group('recordingQualityTimelineEvent', () {
    test('is absent for anything but an AR recording', () {
      expect(recordingQualityTimelineEvent(null), isNull);
      expect(
        recordingQualityTimelineEvent(
          const AnchorMediaAttachment(type: AnchorMediaType.arSnapshot),
        ),
        isNull,
      );
    });

    test('is ready to publish when the captured frame rate is healthy', () {
      final event = recordingQualityTimelineEvent(
        const AnchorMediaAttachment(
          type: AnchorMediaType.arRecording,
          duration: Duration(seconds: 10),
          frameCount: 300,
          targetFps: 30,
        ),
      );

      expect(event, isNotNull);
      expect(event!.needsAttention, isFalse);
      expect(event.label, 'Ready to publish - Captured 30.0 of 30 fps target');
    });

    test('falls back to a generic label without frame statistics', () {
      final event = recordingQualityTimelineEvent(
        const AnchorMediaAttachment(type: AnchorMediaType.arRecording),
      );

      expect(event!.needsAttention, isFalse);
      expect(event.label, 'Ready to publish - Profile captured');
    });

    test('needs attention while a low frame rate is not yet reviewed', () {
      final event = recordingQualityTimelineEvent(
        const AnchorMediaAttachment(
          type: AnchorMediaType.arRecording,
          duration: Duration(seconds: 10),
          frameCount: 100,
          targetFps: 30,
        ),
      );

      expect(event!.needsAttention, isTrue);
      expect(event.label, 'Quality review pending');
    });

    test('stops needing attention once the review is accepted', () {
      final event = recordingQualityTimelineEvent(
        AnchorMediaAttachment(
          type: AnchorMediaType.arRecording,
          duration: const Duration(seconds: 10),
          frameCount: 100,
          targetFps: 30,
          recordingQualityReviewedAt: DateTime.utc(2026, 5, 30, 12),
        ),
      );

      expect(event!.needsAttention, isFalse);
      expect(event.label, startsWith('Quality review accepted - Reviewed '));
    });
  });

  group('linkedWallCountLabel', () {
    test('pluralises', () {
      expect(linkedWallCountLabel(1), '1 linked wall');
      expect(linkedWallCountLabel(3), '3 linked walls');
    });
  });

  group('nearbyAnchorsFor', () {
    final here = _memory('here', latitude: 0, longitude: 0);
    // About 111 m per 0.001 degree of latitude.
    final north = _memory('north', latitude: 0.001, longitude: 0);
    final east = _memory('east', latitude: 0, longitude: 0.002);
    final far = _memory('far', latitude: 0, longitude: -0.05);
    final farther = _memory('farther', latitude: -0.2, longitude: 0);

    test('lists the closest memories first and never the memory itself', () {
      final result = nearbyAnchorsFor(
        here,
        [here, farther, far, east, north],
      );

      expect(
        [for (final anchor in result) anchor.memory.id],
        ['north', 'east', 'far'],
      );
    });

    test('honours the limit', () {
      expect(nearbyAnchorsFor(here, [here, north, east], limit: 1), hasLength(1));
      expect(nearbyAnchorsFor(here, [here]), isEmpty);
    });

    test('reports direction and a readable distance', () {
      final result = nearbyAnchorsFor(here, [here, north, east, far]);

      expect(result[0].directionLabel, 'N');
      expect(result[0].distanceLabel, '111 m');
      expect(result[1].directionLabel, 'E');
      expect(result[2].directionLabel, 'W');
      expect(result[2].distanceLabel, '5.6 km');
    });
  });

  group('wallTrailSessionFor', () {
    final stopA = _memory('a', latitude: 0.001, longitude: 0);
    final stopB = _memory('b', latitude: 0.002, longitude: 0);
    final stopC = _memory('c', latitude: 0.003, longitude: 0);
    final other = _memory('other', latitude: 0.5, longitude: 0.5);
    final wall = _wall(['c', 'a', 'b'], title: 'Old town');

    test('orders stops from the viewer and focuses the viewed memory', () {
      final session = wallTrailSessionFor(
        wall: wall,
        focusedMemory: stopB,
        memories: [stopA, stopB, stopC, other],
        originLatitude: 0,
        originLongitude: 0,
      );

      expect(session.memoryIds, ['a', 'b', 'c']);
      expect(session.focusedMemoryId, 'b');
      expect(session.title, 'Old town trail');
      expect(session.source, ARTrailSource.memoryDetails);
      expect(session.sourceWallId, wall.id);
    });

    test('focuses the first stop when the viewed memory is not on the wall',
        () {
      final session = wallTrailSessionFor(
        wall: wall,
        focusedMemory: other,
        memories: [stopA, stopB, stopC, other],
        originLatitude: 0,
        originLongitude: 0,
      );

      expect(session.focusedMemoryId, session.memoryIds.first);
    });

    test('keeps the wall order when no linked memory can be resolved', () {
      final session = wallTrailSessionFor(
        wall: wall,
        focusedMemory: other,
        memories: [other],
        originLatitude: 0,
        originLongitude: 0,
      );

      expect(session.memoryIds, ['c', 'a', 'b']);
    });
  });
}

AnchorMemory _memory(
  String id, {
  double latitude = -6.9175,
  double longitude = 107.6191,
  AnchorSyncStatus syncStatus = AnchorSyncStatus.synced,
  AnchorSyncReason syncReason = AnchorSyncReason.none,
  AnchorModerationStatus moderationStatus = AnchorModerationStatus.approved,
  int reportCount = 0,
  String? reportReason,
}) {
  return AnchorMemory(
    id: id,
    title: 'Memory $id',
    caption: 'Caption $id',
    distanceLabel: '7 m',
    capturedAgo: 'Just now',
    locationLabel: '$latitude, $longitude',
    latitude: latitude,
    longitude: longitude,
    reactions: 0,
    captureMetadata: const AnchorCaptureMetadata(
      altitudeMeters: 714.2,
      headingDegrees: 245,
      pitchDegrees: -2,
      rollDegrees: 0.4,
      gpsAccuracyMeters: 3.2,
      anchorType: 'Hybrid geo/orientation',
      captureSource: 'GPS + compass + gyro',
    ),
    syncStatus: syncStatus,
    syncReason: syncReason,
    moderationStatus: moderationStatus,
    reportCount: reportCount,
    reportReason: reportReason,
  );
}

ARWall _wall(List<String> linkedMemoryIds, {required String title}) {
  return ARWall(
    id: 'wall_1',
    title: title,
    description: 'A wall',
    distanceLabel: '10 m',
    memberCount: 2,
    itemCount: linkedMemoryIds.length,
    isPublic: true,
    isActive: true,
    items: const [],
    linkedMemoryIds: linkedMemoryIds,
  );
}
