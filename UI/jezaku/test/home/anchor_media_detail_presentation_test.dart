import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/presentation/anchor_media_detail_presentation.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:jejaku/features/sync/models/anchor_media_sync_manifest.dart';
import 'package:material_ui/material_ui.dart';

AnchorMemory _memory({AnchorMediaAttachment? attachment}) {
  return AnchorMemory(
    id: 'media_detail',
    title: 'AR capture',
    caption: 'Recorded in the AR viewer.',
    distanceLabel: '7 m',
    capturedAgo: 'Just now',
    locationLabel: '-6.9175, 107.6191',
    latitude: -6.9175,
    longitude: 107.6191,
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
    mediaAttachment: attachment,
  );
}

AnchorMediaSyncManifest _manifest({
  required bool requiresUpload,
  AnchorMediaUploadStatus status = AnchorMediaUploadStatus.queued,
  int retryCount = 0,
  String? errorMessage,
}) {
  return AnchorMediaSyncManifest(
    type: AnchorMediaType.arSnapshot,
    summaryLabel: 'AR snapshot',
    isStored: false,
    requiresUpload: requiresUpload,
    byteLength: 10,
    hasSourceFile: false,
    uploadStatus: status,
    retryCount: retryCount,
    errorMessage: errorMessage,
  );
}

const _snapshot = AnchorMediaAttachment(type: AnchorMediaType.arSnapshot);

const _recording = AnchorMediaAttachment(
  type: AnchorMediaType.arRecording,
  filePath: '  /tmp/jejaku_clip.mp4  ',
  duration: Duration(seconds: 1),
  frameCount: 3,
  targetFps: 30,
  videoBitrateKbps: 6000,
  outputFormat: 'mp4',
  includesAudio: false,
  fileSizeBytes: 2048,
);

List<String> _labels(List<MediaDetailRowData> rows) =>
    [for (final row in rows) row.label];

MediaDetailRowData _row(List<MediaDetailRowData> rows, String label) =>
    rows.singleWhere((row) => row.label == label);

void main() {
  group('formatByteLength', () {
    test('words bytes, kilobytes and megabytes', () {
      expect(formatByteLength(512), '512 B');
      expect(formatByteLength(2048), '2.0 KB');
      expect(formatByteLength(3 * 1024 * 1024), '3.0 MB');
    });
  });

  group('attachmentAvailabilityLabel', () {
    test('prefers attached bytes, then a file, then a stored id', () {
      expect(
        attachmentAvailabilityLabel(
          AnchorMediaAttachment(
            type: AnchorMediaType.arSnapshot,
            bytes: Uint8List(1),
            filePath: '/tmp/a.png',
            mediaId: 'm1',
          ),
        ),
        'Preview attached',
      );
      expect(
        attachmentAvailabilityLabel(
          const AnchorMediaAttachment(
            type: AnchorMediaType.arSnapshot,
            filePath: '/tmp/a.png',
            mediaId: 'm1',
          ),
        ),
        'File-backed media',
      );
      expect(
        attachmentAvailabilityLabel(
          const AnchorMediaAttachment(
            type: AnchorMediaType.arSnapshot,
            mediaId: 'm1',
          ),
        ),
        'Stored media',
      );
      expect(attachmentAvailabilityLabel(_snapshot), 'Media pending');
    });
  });

  group('recordingEncodingLabel', () {
    test('joins format and bitrate, and is null without either', () {
      expect(recordingEncodingLabel(_recording), 'MP4 - 6.0 Mbps');
      expect(recordingEncodingLabel(_snapshot), isNull);
    });
  });

  test('every upload status has its own icon', () {
    final icons = {
      for (final status in AnchorMediaUploadStatus.values)
        mediaUploadIcon(status),
    };
    expect(icons.length, AnchorMediaUploadStatus.values.length);
    expect(
      mediaUploadIcon(AnchorMediaUploadStatus.failed),
      Icons.error_outline,
    );
  });

  group('mediaDetailRows', () {
    test('a bare attachment only has its availability', () {
      final rows = mediaDetailRows(
        attachment: _snapshot,
        resolvedMedia: null,
        uploadManifest: null,
      );

      expect(_labels(rows), ['Availability']);
      expect(_row(rows, 'Availability').value, 'Media pending');
    });

    test('the resolver wins over the attachment for ids and availability', () {
      const attachment = AnchorMediaAttachment(
        type: AnchorMediaType.arSnapshot,
        mediaId: 'media_1',
        storagePath: 'media/media_1.png',
      );
      final resolved = const AnchorResolvedMedia(attachment: attachment);

      final rows = mediaDetailRows(
        attachment: attachment,
        resolvedMedia: resolved,
        uploadManifest: null,
      );

      expect(_row(rows, 'Availability').value, resolved.availabilityLabel);
      expect(_row(rows, 'Media ID').value, 'media_1');
      expect(_row(rows, 'Storage').value, 'media/media_1.png');
    });

    test('shows the upload state and retries when an upload is needed', () {
      final rows = mediaDetailRows(
        attachment: _snapshot,
        resolvedMedia: null,
        uploadManifest: _manifest(
          requiresUpload: true,
          status: AnchorMediaUploadStatus.failed,
          retryCount: 2,
          errorMessage: 'Network down',
        ),
      );

      expect(_row(rows, 'Upload').value, 'Media failed - 2 retries');
      expect(_row(rows, 'Upload').icon, Icons.error_outline);
      expect(_row(rows, 'Upload issue').value, 'Network down');
    });

    test('says no upload is needed and hides a stale upload error', () {
      final rows = mediaDetailRows(
        attachment: _snapshot,
        resolvedMedia: null,
        uploadManifest: _manifest(
          requiresUpload: false,
          errorMessage: 'old error',
        ),
      );

      expect(_row(rows, 'Upload').value, 'No media upload needed');
      expect(_labels(rows), isNot(contains('Upload issue')));
    });

    test('an AR recording lists its quality, encoding and capture options', () {
      final rows = mediaDetailRows(
        attachment: _recording,
        resolvedMedia: null,
        uploadManifest: null,
      );

      expect(
        _labels(rows),
        containsAllInOrder([
          'Availability',
          'Source file',
          'Quality',
          'Quality review',
          'Encoding',
          'Visual',
          'Audio',
          'Recording size',
        ]),
      );
      expect(_row(rows, 'Source file').value, '/tmp/jejaku_clip.mp4');
      expect(
        _row(rows, 'Quality').value,
        'Low captured FPS - Captured 3.0 of 30 fps target',
      );
      expect(_row(rows, 'Quality review').value, 'Quality review pending');
      expect(_row(rows, 'Encoding').value, 'MP4 - 6.0 Mbps');
      expect(_row(rows, 'Visual').value, 'AR visual overlay');
      expect(_row(rows, 'Audio').value, 'Silent');
    });

    test('a snapshot has no recording rows', () {
      final rows = mediaDetailRows(
        attachment: _snapshot,
        resolvedMedia: null,
        uploadManifest: null,
      );

      expect(_labels(rows), isNot(contains('Visual')));
      expect(_labels(rows), isNot(contains('Audio')));
    });
  });

  group('modelDetailRows', () {
    test('has no rows for an attachment without model details', () {
      expect(modelDetailRows(_snapshot), isEmpty);
    });
  });

  group('captureDetailRows', () {
    test('lists where and how the memory was captured, in order', () {
      final memory = _memory();
      final rows = captureDetailRows(memory);

      expect(_labels(rows), [
        'Location',
        'Altitude',
        'Heading',
        'Pitch / Roll',
        'Accuracy',
        'Anchor',
        'Source',
        'Calibration',
        'Cloud anchor',
        'Captured',
      ]);
      expect(_row(rows, 'Location').value, '-6.9175, 107.6191');
      expect(_row(rows, 'Altitude').value, '714.2 m');
      expect(_row(rows, 'Anchor').value, 'Hybrid geo/orientation');
      expect(_row(rows, 'Source').value, 'GPS + compass + gyro');
      expect(_row(rows, 'Captured').value, memory.capturedTimelineLabel);
    });
  });
}
