import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/models/frame_audience.dart';
import 'package:jejaku/features/home/services/anchor_memory_rules.dart';

AnchorMemory _memory(
  String id, {
  bool isPrivate = false,
  AnchorSyncStatus syncStatus = AnchorSyncStatus.synced,
  AnchorSyncReason syncReason = AnchorSyncReason.none,
  DateTime? capturedAt,
  double gpsAccuracyMeters = 3.2,
}) {
  return AnchorMemory(
    id: id,
    title: 'Memory $id',
    caption: 'Caption $id',
    distanceLabel: '7 m',
    capturedAgo: 'Just now',
    locationLabel: '-6.9175, 107.6191',
    latitude: -6.9175,
    longitude: 107.6191,
    reactions: 0,
    isPrivate: isPrivate,
    capturedAt: capturedAt,
    syncStatus: syncStatus,
    syncReason: syncReason,
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: 714.2,
      headingDegrees: 245,
      pitchDegrees: -2,
      rollDegrees: 0.4,
      gpsAccuracyMeters: gpsAccuracyMeters,
      anchorType: 'Hybrid geo/orientation',
      captureSource: 'GPS + compass + gyro',
    ),
  );
}

/// A frame the service already holds, in sync with it.
AnchorMemory _published(String id, {bool isPrivate = true}) {
  final memory = _memory(id, isPrivate: isPrivate);
  return memory.copyWith(
    serverMemoryId: 'srv_$id',
    serverAudience: memory.audience,
  );
}

List<String> _ids(List<AnchorMemory> memories) =>
    [for (final memory in memories) memory.id];

void main() {
  group('replaceMemory', () {
    test('changes only the memory with the id and keeps the order', () {
      final memories = [_memory('a'), _memory('b'), _memory('c')];

      final result = replaceMemory(
        memories,
        'b',
        (memory) => memory.copyWith(title: 'Changed'),
      );

      expect(_ids(result), ['a', 'b', 'c']);
      expect(result[1].title, 'Changed');
      expect(result[0], same(memories[0]));
      expect(result[2], same(memories[2]));
    });

    test('leaves everything as it is for an unknown id', () {
      final memories = [_memory('a')];

      final result = replaceMemory(memories, 'zzz', (m) => m.copyWith(title: 'x'));

      expect(result.single, same(memories.single));
    });
  });

  group('sync state after a local change', () {
    test('an uploading memory keeps uploading, the rest are queued', () {
      expect(
        syncStatusAfterLocalChange(AnchorSyncStatus.uploading),
        AnchorSyncStatus.uploading,
      );
      for (final status in [
        AnchorSyncStatus.synced,
        AnchorSyncStatus.queued,
        AnchorSyncStatus.failed,
      ]) {
        expect(syncStatusAfterLocalChange(status), AnchorSyncStatus.queued);
      }
    });

    test('a new capture stays one, the rest become metadata updates', () {
      expect(
        syncReasonAfterLocalChange(AnchorSyncReason.newCapture),
        AnchorSyncReason.newCapture,
      );
      for (final reason in [
        AnchorSyncReason.none,
        AnchorSyncReason.metadataUpdate,
        AnchorSyncReason.serverUpdate,
      ]) {
        expect(
          syncReasonAfterLocalChange(reason),
          AnchorSyncReason.metadataUpdate,
        );
      }
    });
  });

  group('anchorTitleFromCaption', () {
    test('keeps a caption of up to 28 characters', () {
      final caption = 'a' * 28;

      expect(anchorTitleFromCaption(caption), caption);
    });

    test('shortens a longer caption to 25 characters and dots', () {
      expect(anchorTitleFromCaption('b' * 29), '${'b' * 25}...');
    });
  });

  group('buildCapturedMemory', () {
    final capturedAt = DateTime.utc(2026, 12, 4, 9, 30);
    final millis = capturedAt.millisecondsSinceEpoch;

    AnchorMemory build({
      Set<String> takenIds = const {},
      String caption = 'Hello',
    }) {
      return buildCapturedMemory(
        takenIds: takenIds,
        caption: caption,
        radiusMeters: 29.6,
        capturedAt: capturedAt,
      );
    }

    test('is a queued new capture named after its caption', () {
      final memory = build(caption: '  Garden gate  ');

      expect(memory.id, 'captured_$millis');
      expect(memory.title, 'Garden gate');
      expect(memory.caption, 'Garden gate');
      expect(memory.distanceLabel, '30 m radius');
      expect(memory.syncStatus, AnchorSyncStatus.queued);
      expect(memory.syncReason, AnchorSyncReason.newCapture);
      expect(memory.reactions, 0);
      expect(memory.locationLabel, '-6.9175, 107.6191');
    });

    test('has a default title and caption for an empty caption', () {
      final memory = build(caption: '   ');

      expect(memory.title, 'New AR memory');
      expect(memory.caption, 'Captured with a 30 m anchor radius.');
    });

    test('moves on past ids taken by captures in the same millisecond', () {
      final memory = build(
        takenIds: {'captured_$millis', 'captured_${millis + 1}'},
      );

      expect(memory.id, 'captured_${millis + 2}');
    });

    test('takes the audience of the flag unless one is given', () {
      expect(build().isPrivate, isFalse);
      expect(
        buildCapturedMemory(
          takenIds: const {},
          caption: 'x',
          radiusMeters: 30,
          capturedAt: capturedAt,
          audience: FrameAudience.private,
        ).isPrivate,
        isTrue,
      );
    });
  });

  group('audience changes', () {
    test('toggling a new capture keeps it a new capture', () {
      final capture = _memory(
        'new',
        syncStatus: AnchorSyncStatus.queued,
        syncReason: AnchorSyncReason.newCapture,
      );

      final toggled = withAudienceToggled(capture);

      expect(toggled.isPrivate, !capture.isPrivate);
      expect(toggled.syncStatus, AnchorSyncStatus.queued);
      expect(toggled.syncReason, AnchorSyncReason.newCapture);
    });

    test('toggling a published frame waits for the service', () {
      final toggled = withAudienceToggled(_published('p'));

      expect(toggled.isPrivate, isFalse);
      expect(toggled.syncStatus, AnchorSyncStatus.queued);
      expect(toggled.syncReason, AnchorSyncReason.serverUpdate);
    });

    test('toggling back to what the service holds settles the frame', () {
      final once = withAudienceToggled(_published('p'));
      final twice = withAudienceToggled(once);

      expect(twice.isPrivate, isTrue);
      expect(twice.syncStatus, AnchorSyncStatus.synced);
      expect(twice.syncReason, AnchorSyncReason.none);
    });

    test('settledMemory leaves other waiting changes alone', () {
      final waiting = _published('p').copyWith(
        syncStatus: AnchorSyncStatus.queued,
        syncReason: AnchorSyncReason.metadataUpdate,
      );

      expect(settledMemory(waiting), same(waiting));
    });
  });

  group('withManualCorrection', () {
    test('a real correction is stamped and relabels the anchor', () {
      final savedAt = DateTime.utc(2026, 12, 4, 9);

      final corrected = withManualCorrection(
        _memory('a'),
        eastMeters: 1,
        northMeters: 0,
        upMeters: 0,
        savedAt: savedAt,
      );

      expect(corrected.captureMetadata.hasManualCorrection, isTrue);
      expect(corrected.captureMetadata.correctionEastMeters, 1);
      expect(corrected.captureMetadata.manualCorrectionSavedAt, savedAt);
      expect(
        corrected.captureMetadata.anchorType,
        'Manually calibrated geo anchor',
      );
    });

    test('zero on every axis removes the correction and keeps the type', () {
      final corrected = withManualCorrection(
        _memory('a'),
        eastMeters: 0,
        northMeters: 0,
        upMeters: 0,
        savedAt: null,
      );

      expect(corrected.captureMetadata.hasManualCorrection, isFalse);
      expect(corrected.captureMetadata.anchorType, 'Hybrid geo/orientation');
    });

    test('an explicit anchor type wins', () {
      final corrected = withManualCorrection(
        _memory('a'),
        eastMeters: 1,
        northMeters: 1,
        upMeters: 1,
        savedAt: DateTime.utc(2026),
        anchorType: 'Custom',
      );

      expect(corrected.captureMetadata.anchorType, 'Custom');
    });
  });

  group('sync results', () {
    test('syncedMemory has nothing waiting', () {
      final synced = syncedMemory(
        _memory(
          'a',
          syncStatus: AnchorSyncStatus.failed,
          syncReason: AnchorSyncReason.metadataUpdate,
        ),
      );

      expect(synced.syncStatus, AnchorSyncStatus.synced);
      expect(synced.syncReason, AnchorSyncReason.none);
    });

    test('publishedMemory remembers what the service holds', () {
      final published = publishedMemory(
        _memory(
          'a',
          syncStatus: AnchorSyncStatus.queued,
          syncReason: AnchorSyncReason.newCapture,
        ),
        serverMemoryId: 'srv_1',
        serverFrameLookId: 'classic',
        serverAudience: FrameAudience.public,
      );

      expect(published.syncStatus, AnchorSyncStatus.synced);
      expect(published.syncReason, AnchorSyncReason.none);
      expect(published.serverMemoryId, 'srv_1');
      expect(published.serverFrameLookId, 'classic');
      expect(published.serverAudience, FrameAudience.public);
    });
  });

  group('moderation actions', () {
    test('a report flags the memory and counts up', () {
      final once = reportedMemory(_memory('a'), 'Spam');
      final twice = reportedMemory(once, 'Rude');

      expect(once.moderationStatus, AnchorModerationStatus.flagged);
      expect(once.reportCount, 1);
      expect(twice.reportCount, 2);
      expect(twice.reportReason, 'Rude');
    });

    test('approving records the review', () {
      final approved = approvedMemory(reportedMemory(_memory('a'), 'Spam'));

      expect(approved.moderationStatus, AnchorModerationStatus.approved);
      expect(approved.reportReason, 'Reviewed and approved');
    });

    test('hiding keeps the reason it was reported for', () {
      final hidden = hiddenMemory(reportedMemory(_memory('a'), 'Spam'));

      expect(hidden.moderationStatus, AnchorModerationStatus.hidden);
      expect(hidden.reportReason, 'Spam');
      expect(
        hiddenMemory(_memory('b')).reportReason,
        'Hidden by moderation',
      );
    });
  });

  group('shouldPersistMemory', () {
    const samples = {'sample'};

    test('keeps every memory that is not a sample', () {
      expect(shouldPersistMemory(_memory('mine'), samples), isTrue);
    });

    test('keeps a sample only once something about it changed', () {
      final pristine = _memory('sample');

      expect(shouldPersistMemory(pristine, samples), isFalse);
      expect(
        shouldPersistMemory(
          pristine.copyWith(syncStatus: AnchorSyncStatus.queued),
          samples,
        ),
        isTrue,
      );
      expect(
        shouldPersistMemory(reportedMemory(pristine, 'Spam'), samples),
        isTrue,
      );
      expect(
        shouldPersistMemory(pristine.copyWith(isPrivate: true), samples),
        isTrue,
      );
    });
  });

  group('pending lists', () {
    final synced = _memory('synced');
    final newCapture = _memory(
      'new',
      syncStatus: AnchorSyncStatus.queued,
      syncReason: AnchorSyncReason.newCapture,
    );
    final update = _memory(
      'update',
      syncStatus: AnchorSyncStatus.queued,
      syncReason: AnchorSyncReason.metadataUpdate,
    );
    final failedServerUpdate = _memory(
      'failed',
      syncStatus: AnchorSyncStatus.failed,
      syncReason: AnchorSyncReason.serverUpdate,
    );
    final all = [synced, newCapture, update, failedServerUpdate];

    test('pending sync is everything not synced', () {
      expect(_ids(pendingSyncMemories(all)), ['new', 'update', 'failed']);
    });

    test('pending upload is the new captures not synced', () {
      expect(_ids(pendingUploadMemories(all)), ['new']);
    });

    test('pending metadata sync is the waiting updates', () {
      expect(_ids(pendingMetadataSyncMemories(all)), ['update', 'failed']);
    });
  });

  group('review queues', () {
    test('moderation queue lists flagged memories, most reported first', () {
      final older = reportedMemory(
        _memory('older', capturedAt: DateTime.utc(2026, 12, 1)),
        'x',
      );
      final newer = reportedMemory(
        _memory('newer', capturedAt: DateTime.utc(2026, 12, 3)),
        'x',
      );
      final undated = reportedMemory(_memory('undated'), 'x');
      final most = reportedMemory(reportedMemory(_memory('most'), 'x'), 'y');

      final queue = moderationQueueOf([
        _memory('clean'),
        older,
        undated,
        newer,
        most,
      ]);

      expect(_ids(queue), ['most', 'newer', 'older', 'undated']);
    });

    test('calibration queue skips hidden and calibrated memories', () {
      final drifting = _memory(
        'drift',
        gpsAccuracyMeters: 20,
        capturedAt: DateTime.utc(2026, 12, 1),
      );
      final driftingNewer = _memory(
        'driftNewer',
        gpsAccuracyMeters: 20,
        capturedAt: DateTime.utc(2026, 12, 3),
      );
      final hidden = hiddenMemory(_memory('hidden', gpsAccuracyMeters: 20));

      final queue = calibrationReviewQueueOf([
        _memory('fine'),
        drifting,
        hidden,
        driftingNewer,
      ]);

      expect(_ids(queue), ['driftNewer', 'drift']);
    });
  });
}
