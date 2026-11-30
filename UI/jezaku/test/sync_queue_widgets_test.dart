import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/sync/widgets/sync_empty_states.dart';
import 'package:jejaku/features/sync/widgets/sync_metadata_pill.dart';
import 'package:jejaku/features/sync/widgets/sync_queue_filter.dart';
import 'package:jejaku/features/sync/widgets/sync_queue_filters.dart';
import 'package:material_ui/material_ui.dart';

AnchorMemory _memory({AnchorMediaAttachment? media}) {
  return AnchorMemory(
    id: 'm1',
    title: 'm1',
    caption: '',
    distanceLabel: '',
    capturedAgo: '',
    locationLabel: '',
    latitude: -6.9175,
    longitude: 107.6191,
    reactions: 0,
    captureMetadata: const AnchorCaptureMetadata(
      altitudeMeters: 0,
      headingDegrees: 0,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: 3,
      anchorType: 'geospatial',
      captureSource: 'device',
    ),
    mediaAttachment: media,
  );
}

AnchorMediaAttachment _recording({required int frameCount}) {
  // 10 seconds at a 30 fps target.
  return AnchorMediaAttachment(
    type: AnchorMediaType.arRecording,
    duration: const Duration(seconds: 10),
    frameCount: frameCount,
    targetFps: 30,
  );
}

Future<void> _pump(WidgetTester tester, Widget child) {
  return tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
}

SyncQueueFilters _filters({
  SyncQueueFilter selected = SyncQueueFilter.all,
  int all = 0,
  int uploads = 0,
  int media = 0,
  int metadata = 0,
  int quality = 0,
  int pendingReviews = 0,
  VoidCallback? onUploadMedia,
  VoidCallback? onSyncUploads,
  VoidCallback? onSyncMetadata,
  VoidCallback? onAcceptReviews,
  ValueChanged<SyncQueueFilter>? onChanged,
}) {
  return SyncQueueFilters(
    selectedFilter: selected,
    allCount: all,
    uploadCount: uploads,
    mediaCount: media,
    metadataCount: metadata,
    qualityCount: quality,
    pendingQualityReviewCount: pendingReviews,
    onUploadMediaPayloads: onUploadMedia,
    onSyncUploads: onSyncUploads,
    onSyncMetadataUpdates: onSyncMetadata,
    onAcceptPendingQualityReviews: onAcceptReviews,
    onChanged: onChanged ?? (_) {},
  );
}

void main() {
  group('hasRecordingQualityIssue', () {
    test('is false without media', () {
      expect(hasRecordingQualityIssue(_memory()), isFalse);
    });

    test('is false for a recording captured near its target FPS', () {
      // 290 frames in 10 s = 29 fps against a 30 fps target.
      expect(
        hasRecordingQualityIssue(
          _memory(media: _recording(frameCount: 290)),
        ),
        isFalse,
      );
    });

    test('is true for a reduced or low FPS recording', () {
      // 22 fps is reduced (< 80%), 10 fps is low (< 50%).
      expect(
        hasRecordingQualityIssue(_memory(media: _recording(frameCount: 220))),
        isTrue,
      );
      expect(
        hasRecordingQualityIssue(_memory(media: _recording(frameCount: 100))),
        isTrue,
      );
    });

    test('is false for a photo even without an FPS target', () {
      expect(
        hasRecordingQualityIssue(
          _memory(
            media: const AnchorMediaAttachment(
              type: AnchorMediaType.cameraPhoto,
            ),
          ),
        ),
        isFalse,
      );
    });
  });

  group('SyncQueueFilters', () {
    testWidgets('summarises the counts with correct pluralisation', (
      tester,
    ) async {
      await _pump(
        tester,
        _filters(all: 1, uploads: 1, media: 2, metadata: 0, quality: 1),
      );

      expect(
        find.text(
          '1 sync item: 1 upload, 2 media payloads, 0 metadata updates, '
          '1 quality issue',
        ),
        findsOneWidget,
      );
    });

    testWidgets('reports the tapped filter', (tester) async {
      SyncQueueFilter? changed;
      await _pump(tester, _filters(onChanged: (f) => changed = f));

      await tester.tap(find.text('Media'));
      await tester.pump();

      expect(changed, SyncQueueFilter.media);
    });

    testWidgets('shows no bulk action on the All filter', (tester) async {
      await _pump(
        tester,
        _filters(all: 3, uploads: 1, media: 1, metadata: 1, quality: 1),
      );

      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('uploads filter offers a mark-synced action', (tester) async {
      var taps = 0;
      await _pump(
        tester,
        _filters(
          selected: SyncQueueFilter.uploads,
          uploads: 2,
          onSyncUploads: () => taps++,
        ),
      );

      expect(find.text('Mark 2 Uploads Synced'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('sync_mark_all_uploads_button')),
      );
      expect(taps, 1);
    });

    testWidgets('media filter offers an upload-payloads action', (
      tester,
    ) async {
      var taps = 0;
      await _pump(
        tester,
        _filters(
          selected: SyncQueueFilter.media,
          media: 1,
          onUploadMedia: () => taps++,
        ),
      );

      expect(find.text('Upload 1 Media Payload'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('sync_upload_all_media_payloads_button')),
      );
      expect(taps, 1);
    });

    testWidgets('metadata filter offers a mark-updates-synced action', (
      tester,
    ) async {
      var taps = 0;
      await _pump(
        tester,
        _filters(
          selected: SyncQueueFilter.metadata,
          metadata: 3,
          onSyncMetadata: () => taps++,
        ),
      );

      expect(find.text('Mark 3 Metadata Updates Synced'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('sync_mark_all_metadata_updates_button')),
      );
      expect(taps, 1);
    });

    testWidgets('quality filter accepts pending reviews only when any', (
      tester,
    ) async {
      var taps = 0;
      await _pump(
        tester,
        _filters(
          selected: SyncQueueFilter.quality,
          quality: 2,
          pendingReviews: 1,
          onAcceptReviews: () => taps++,
        ),
      );

      expect(find.text('Accept 1 Quality Review'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('sync_accept_all_quality_reviews_button')),
      );
      expect(taps, 1);
    });

    testWidgets('quality filter without pending reviews has no accept button', (
      tester,
    ) async {
      await _pump(
        tester,
        _filters(selected: SyncQueueFilter.quality, quality: 2),
      );

      expect(
        find.byKey(const ValueKey('sync_accept_all_quality_reviews_button')),
        findsNothing,
      );
    });

    testWidgets('a bulk action with nothing to do is not shown', (
      tester,
    ) async {
      await _pump(tester, _filters(selected: SyncQueueFilter.uploads));

      expect(
        find.byKey(const ValueKey('sync_mark_all_uploads_button')),
        findsNothing,
      );
    });
  });

  group('FilteredEmptySyncState', () {
    const titles = {
      SyncQueueFilter.all: 'All memories synced',
      SyncQueueFilter.uploads: 'No uploads pending',
      SyncQueueFilter.media: 'No media uploads pending',
      SyncQueueFilter.metadata: 'No metadata updates pending',
      SyncQueueFilter.quality: 'No quality issues pending',
    };

    for (final entry in titles.entries) {
      testWidgets('explains an empty ${entry.key.name} filter', (
        tester,
      ) async {
        await _pump(tester, FilteredEmptySyncState(filter: entry.key));

        expect(find.text(entry.value), findsOneWidget);
      });
    }
  });

  group('EmptySyncState', () {
    testWidgets('says everything is synced', (tester) async {
      await _pump(
        tester,
        EmptySyncState(
          deliveryEntries: const [],
          onClearDeliveryLog: () {},
        ),
      );

      expect(find.text('All memories synced'), findsOneWidget);
    });
  });

  group('SyncMetadataPill', () {
    testWidgets('shows its icon and label', (tester) async {
      await _pump(
        tester,
        const SyncMetadataPill(icon: Icons.edit_note, label: 'Caption'),
      );

      expect(find.text('Caption'), findsOneWidget);
      expect(find.byIcon(Icons.edit_note), findsOneWidget);
    });
  });
}
