import 'package:ar_engine/ar_engine.dart';
import 'package:ar_engine_testkit/ar_engine_testkit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/services/ar_memory_cloud_anchor_hosting_service.dart';
import 'package:jejaku/features/ar_viewer/services/ar_memory_scene_sync_service.dart';
import 'package:jejaku/features/ar_viewer/services/cloud_anchor_host_coordinator.dart';
import 'package:jejaku/features/ar_viewer/services/cloud_anchor_scheduler.dart';
import 'package:jejaku/features/ar_viewer/services/native_scene_sync_runner.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

const _origin = JejakuGeoOrigin(
  latitude: -6.9175,
  longitude: 107.6191,
  altitudeMeters: 714,
);

const _blocked = ARSessionReadiness(
  level: ARSessionReadinessLevel.blocked,
  label: 'Camera feed stale',
  detailLabel: 'Move the device slowly; restart AR if the view is frozen.',
  canPlaceAnchors: false,
  canCaptureSnapshot: false,
  canRecord: false,
  primaryIssue: ARSessionHealthIssue.staleCameraFrame,
);

/// Hosting that records what it was asked and answers with [result].
class _FakeHostingService extends ARMemoryCloudAnchorHostingService {
  _FakeHostingService([this.result = const ARMemoryCloudAnchorHostingResult()]);

  final ARMemoryCloudAnchorHostingResult result;
  final List<List<String>> hostedBatches = <List<String>>[];

  @override
  Future<ARMemoryCloudAnchorHostingResult> hostMissingCloudAnchorsWithReport({
    required JejakuMemoryCloudAnchorManager manager,
    required Iterable<AnchorMemory> memories,
    required Iterable<JejakuPlacedMemory> placedMemories,
    int ttlDays = 30,
    Duration renewBefore = const Duration(days: 3),
    DateTime? hostedAt,
  }) async {
    hostedBatches.add([for (final placed in placedMemories) placed.memory.id]);
    return result;
  }
}

class _Harness {
  _Harness({
    required this.controller,
    required this.scene,
    required this.hosting,
  }) {
    scheduler = CloudAnchorScheduler(
      onRetryDue: () {},
      onMaintenanceDue: () {},
    );
    runner = NativeSceneSyncRunner(
      syncService: const ARMemorySceneSyncService(),
      hostingService: hosting,
      hostCoordinator: CloudAnchorHostCoordinator(),
      scheduler: scheduler,
      diagnosticsSessionId: 'session-1',
      diagnosticsSessionStartedAt: DateTime.utc(2026, 12, 3, 9),
      isCurrentScene: (candidate) => sceneIsCurrent && candidate == scene,
      cloudAnchorsEnabled: () => cloudAnchorsEnabled,
      cloudAnchorManager: () => manager,
      unsupportedSessionFeatureKeys: () => const <String>{'depth'},
      onSynced: (request, result, tookMs) => synced.add(result),
      onHostedRecords: hostedRecords.addAll,
      publishDiagnostics: published.add,
      now: () => DateTime.utc(2026, 12, 3, 9, 30),
    );
  }

  final ARController controller;
  final JejakuMemoryARScene scene;
  final _FakeHostingService hosting;
  late final CloudAnchorScheduler scheduler;
  late final NativeSceneSyncRunner runner;
  late final JejakuMemoryCloudAnchorManager manager =
      JejakuMemoryCloudAnchorManager(controller: controller);

  bool sceneIsCurrent = true;
  bool cloudAnchorsEnabled = false;
  final synced = <JejakuMemorySceneSyncResult>[];
  final hostedRecords = <JejakuMemoryCloudAnchor>[];
  final published = <ARMemorySceneDiagnostics>[];

  NativeSceneSyncRequest request({
    List<AnchorMemory>? memories,
    ARSessionReadiness? readiness,
  }) {
    return NativeSceneSyncRequest(
      scene: scene,
      memories: memories ?? [_memory('memory')],
      origin: _origin,
      mediaPreviewBytesByMemoryId: const {},
      mediaIdsByMemoryId: const {},
      sessionPlacementsByMemoryId: const {},
      nativeSessionStartedAt: DateTime.utc(2026, 12, 3, 9),
      placementReadiness: readiness,
    );
  }
}

void main() {
  late ArEngineTestHarness arHarness;

  setUp(() {
    arHarness = ArEngineTestHarness.install();
  });

  tearDown(() {
    arHarness.restore();
  });

  Future<_Harness> createHarness({
    ARMemoryCloudAnchorHostingResult? hostingResult,
  }) async {
    final controller = await ARController.create(
      const ARSessionConfig(cloudAnchorsEnabled: true),
    );
    final harness = _Harness(
      controller: controller,
      scene: JejakuMemoryARScene(controller: controller),
      hosting: hostingResult == null
          ? _FakeHostingService()
          : _FakeHostingService(hostingResult),
    );
    addTearDown(() async {
      harness.scheduler.cancelAll();
      await controller.dispose();
    });
    return harness;
  }

  test('syncs the snapshot, reports it and publishes diagnostics', () async {
    final harness = await createHarness();

    final completed = await harness.runner.run(harness.request());

    expect(completed, isTrue);
    expect(harness.synced, hasLength(1));
    expect(harness.synced.single.added.single.memory.id, 'memory');
    final diagnostics = harness.published.single;
    expect(diagnostics.sessionId, 'session-1');
    expect(diagnostics.activeMemoryCount, 1);
    expect(diagnostics.addedMemoryCount, 1);
    expect(diagnostics.cloudAnchorsEnabled, isFalse);
    expect(diagnostics.lastSyncedAt, DateTime.utc(2026, 12, 3, 9, 30));
    expect(diagnostics.unsupportedSessionFeatureKeys, contains('depth'));
    expect(harness.hosting.hostedBatches, isEmpty);
    expect(harness.scheduler.hasRetryScheduled, isFalse);
  });

  test('abandons the pass when the scene was replaced during the sync',
      () async {
    final harness = await createHarness()
      ..cloudAnchorsEnabled = true
      ..sceneIsCurrent = false;

    final completed = await harness.runner.run(harness.request());

    expect(completed, isFalse);
    expect(harness.synced, hasLength(1));
    expect(harness.hosting.hostedBatches, isEmpty);
    expect(harness.published, isEmpty);
    expect(harness.scheduler.hasRetryScheduled, isFalse);
  });

  test('a blocked AR session defers placement without hosting or a retry',
      () async {
    final harness = await createHarness()..cloudAnchorsEnabled = true;

    final completed = await harness.runner.run(
      harness.request(readiness: _blocked),
    );

    expect(completed, isTrue);
    expect(harness.synced.single.isPlacementDeferred, isTrue);
    expect(harness.hosting.hostedBatches, isEmpty);
    expect(harness.scheduler.hasRetryScheduled, isFalse);
    expect(harness.published.single.addedMemoryCount, 0);
  });

  test('hosts the placed frames and hands the new records to the owner',
      () async {
    final harness = await createHarness(
      hostingResult: const ARMemoryCloudAnchorHostingResult(
        records: [
          JejakuMemoryCloudAnchor(
            memoryId: 'memory',
            localAnchorId: 'anchor-memory',
            cloudAnchorId: 'cloud-memory',
          ),
        ],
      ),
    )
      ..cloudAnchorsEnabled = true;

    final completed = await harness.runner.run(harness.request());

    expect(completed, isTrue);
    expect(harness.hosting.hostedBatches, [
      ['memory'],
    ]);
    expect(harness.hostedRecords.single.cloudAnchorId, 'cloud-memory');
    expect(harness.scheduler.hasRetryScheduled, isFalse);
  });

  test('does not host while cloud anchors are off for the session', () async {
    final harness = await createHarness();

    await harness.runner.run(harness.request());

    expect(harness.hosting.hostedBatches, isEmpty);
    expect(harness.hostedRecords, isEmpty);
  });

  test('a hosting failure schedules a retry and shows it in diagnostics',
      () async {
    final harness = await createHarness(
      hostingResult: const ARMemoryCloudAnchorHostingResult(
        failedMemoryIds: {'memory'},
        failureReasons: {
          'memory': ARMemoryCloudAnchorHostingFailureReason.nativeError,
        },
      ),
    )
      ..cloudAnchorsEnabled = true;

    final completed = await harness.runner.run(harness.request());

    expect(completed, isTrue);
    expect(harness.scheduler.hasRetryScheduled, isTrue);
    final diagnostics = harness.published.single;
    expect(diagnostics.failedCloudAnchorHostMemoryIds, {'memory'});
    expect(diagnostics.nextCloudAnchorRetryDelay, isNotNull);
    expect(diagnostics.cloudAnchorRetryAttempt, greaterThan(0));
  });

  test('a later pass without failures clears the pending retry', () async {
    final failing = await createHarness(
      hostingResult: const ARMemoryCloudAnchorHostingResult(
        failedMemoryIds: {'memory'},
      ),
    )
      ..cloudAnchorsEnabled = true;
    await failing.runner.run(failing.request());
    expect(failing.scheduler.hasRetryScheduled, isTrue);

    failing.cloudAnchorsEnabled = false;
    await failing.runner.run(failing.request());

    expect(failing.scheduler.hasRetryScheduled, isFalse);
    expect(failing.published.last.nextCloudAnchorRetryDelay, isNull);
  });
}

AnchorMemory _memory(String id) {
  return AnchorMemory(
    id: id,
    title: id,
    caption: 'Pinned in AR.',
    distanceLabel: '12 m N',
    capturedAgo: 'Today',
    locationLabel: 'Bandung',
    latitude: -6.9174,
    longitude: 107.6192,
    reactions: 0,
    captureMetadata: const AnchorCaptureMetadata(
      altitudeMeters: 714,
      headingDegrees: 45,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: 3,
      anchorType: 'Hybrid geo/orientation',
      captureSource: 'GPS + compass',
    ),
  );
}
