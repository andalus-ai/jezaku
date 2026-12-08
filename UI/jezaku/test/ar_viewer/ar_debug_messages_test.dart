import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_debug_messages.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

JejakuPlacedMemory _placed(String id, {int? textureBytes}) {
  return JejakuPlacedMemory(
    memory: JejakuGeoAnchor(
      id: id,
      latitude: -6.9,
      longitude: 107.6,
      metadata: {
        if (textureBytes != null) 'photoTextureByteLength': textureBytes,
      },
    ),
    anchorId: 'anchor-$id',
    nodeId: 'node-$id',
  );
}

void main() {
  group('ids', () {
    test('joins without spaces', () {
      expect(ARDebugMessages.ids(['a', 'b', 'c']), '[a,b,c]');
    });

    test('empty is empty brackets', () {
      expect(ARDebugMessages.ids(const []), '[]');
    });
  });

  test('sessionCreated names the generation and start time', () {
    expect(
      ARDebugMessages.sessionCreated(
        generation: 3,
        sessionStartedAt: DateTime.utc(2026, 12, 9, 1, 2, 3),
      ),
      'native view created generation=3 '
      'sessionStartedAt=2026-12-09T01:02:03.000Z '
      '(poses captured earlier are stale)',
    );
  });

  test('originMoved reports the distance and the resync threshold', () {
    const from = JejakuGeoOrigin(latitude: -6.9, longitude: 107.6);
    // 0.0001 degrees of latitude is about 11.1 m.
    const to = JejakuGeoOrigin(latitude: -6.9001, longitude: 107.6);
    final message = ARDebugMessages.originMoved(from, to);
    expect(message, startsWith('moved 11.1m (>10.0m): '));
    expect(
      message,
      endsWith('clearing session placements and re-syncing the scene'),
    );
  });

  group('selection', () {
    test('lists native and pinned frames', () {
      expect(
        ARDebugMessages.selection(
          focusedMemoryId: 'm2',
          candidateCount: 5,
          nativeIds: ['m1', 'm2'],
          pinnedIds: ['m2'],
        ),
        'focused=m2 candidates=5 native=[m1,m2] pinned=[m2]',
      );
    });

    test('shows a dash when nothing is focused', () {
      expect(
        ARDebugMessages.selection(
          focusedMemoryId: null,
          candidateCount: 0,
          nativeIds: const [],
          pinnedIds: const [],
        ),
        'focused=- candidates=0 native=[] pinned=[]',
      );
    });
  });

  test('planner lists the GPS placed frames', () {
    expect(ARDebugMessages.planner(['a', 'b']), 'gpsPlaced=[a,b]');
  });

  test('readiness lists the issue names with spaces, as a list prints', () {
    expect(
      ARDebugMessages.readiness(
        canPlaceAnchors: false,
        issueNames: ['tracking', 'light'],
      ),
      'canPlace=false issues=[tracking, light]',
    );
    expect(
      ARDebugMessages.readiness(canPlaceAnchors: true, issueNames: const []),
      'canPlace=true issues=[]',
    );
  });

  group('placementSource', () {
    test('a session pose wins over the GPS planner', () {
      expect(
        ARDebugMessages.placementSource(
          memoryId: 'm',
          hasSessionPose: true,
          plannedFromGps: true,
        ),
        'm:session-pose',
      );
    });

    test('GPS planner when there is no session pose', () {
      expect(
        ARDebugMessages.placementSource(
          memoryId: 'm',
          hasSessionPose: false,
          plannedFromGps: true,
        ),
        'm:gps-planner',
      );
    });

    test('geo coordinates otherwise', () {
      expect(
        ARDebugMessages.placementSource(
          memoryId: 'm',
          hasSessionPose: false,
          plannedFromGps: false,
        ),
        'm:geo',
      );
    });
  });

  group('scene sync', () {
    test('textureSentKilobytes counts added and updated frames only', () {
      final scene = JejakuMemorySceneSyncResult(
        added: [_placed('a', textureBytes: 2048)],
        updated: [_placed('b', textureBytes: 1024), _placed('c')],
        removed: [_placed('d', textureBytes: 999999)],
        active: [_placed('e', textureBytes: 999999)],
      );
      expect(ARDebugMessages.textureSentKilobytes(scene), 3);
    });

    test('textureSentKilobytes is zero for an empty sync', () {
      expect(
        ARDebugMessages.textureSentKilobytes(const JejakuMemorySceneSyncResult()),
        0,
      );
    });

    test('sceneSync summarises ids, sources, timing and texture', () {
      final scene = JejakuMemorySceneSyncResult(
        added: [_placed('a', textureBytes: 4096)],
        updated: [_placed('b')],
        removed: [_placed('c')],
        active: [_placed('a'), _placed('b')],
      );
      expect(
        ARDebugMessages.sceneSync(
          scene: scene,
          sources: ['a:geo', 'b:gps-planner'],
          tookMs: 42,
        ),
        'sync took=42ms textureSent=4KB deferred=false '
        'added=[a] updated=[b] removed=[c] active=[a,b] '
        'sources=[a:geo,b:gps-planner]',
      );
    });
  });
}
