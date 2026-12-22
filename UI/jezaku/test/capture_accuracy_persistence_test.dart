import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_memory_rules.dart';
import 'package:jejaku/features/home/services/anchor_memory_store.dart';
import 'package:jejaku/features/sync/models/anchor_sync_payload.dart';
import 'package:jejaku/features/sync/services/local_first_sync_runtime.dart';
import 'package:shared_preferences/shared_preferences.dart';

AnchorMemory _captured({double? altitudeAccuracy, double? headingSpread}) {
  return buildCapturedMemory(
    takenIds: const <String>{},
    caption: 'Accuracy',
    radiusMeters: 30,
    capturedAt: DateTime.utc(2026, 12, 21, 9),
    latitude: 1.5,
    longitude: 103.7,
    altitudeAccuracyMeters: altitudeAccuracy,
    headingSpreadDegrees: headingSpread,
  );
}

Future<SharedPreferencesAnchorMemoryStore> _store(
  Map<String, Object> initial,
) async {
  SharedPreferences.setMockInitialValues(initial);
  final preferences = await SharedPreferences.getInstance();
  return SharedPreferencesAnchorMemoryStore(
    preferences: preferences,
    key: 'test.accuracy',
  );
}

Map<String, Object?> _payloadJson(AnchorMemory memory) {
  final builder = AnchorSyncPayloadBuilder(
    runtime: const LocalFirstSyncRuntime(
      offlineMode: false,
      useDummyData: false,
      profileMode: 'default',
      apiBaseUrl: 'http://localhost:7100',
      backendHost: 'localhost:7100',
      tenantRealm: 'jezaku',
    ),
  );
  return builder.memoryPayload(memory).toJson();
}

void main() {
  group('captured memory metadata', () {
    test('carries the altitude accuracy and compass spread', () {
      final metadata = _captured(
        altitudeAccuracy: 4.5,
        headingSpread: 2.5,
      ).captureMetadata;

      expect(metadata.altitudeAccuracyMeters, 4.5);
      expect(metadata.headingSpreadDegrees, 2.5);
    });

    test('leaves them unknown when the device gave none', () {
      final metadata = _captured().captureMetadata;

      expect(metadata.altitudeAccuracyMeters, isNull);
      expect(metadata.headingSpreadDegrees, isNull);
    });

    test('copyWith keeps them unless replaced', () {
      final metadata = _captured(
        altitudeAccuracy: 4.5,
        headingSpread: 2.5,
      ).captureMetadata;

      final moved = metadata.copyWith(correctionEastMeters: 1);
      expect(moved.altitudeAccuracyMeters, 4.5);
      expect(moved.headingSpreadDegrees, 2.5);

      final replaced = metadata.copyWith(altitudeAccuracyMeters: 9);
      expect(replaced.altitudeAccuracyMeters, 9);
      expect(replaced.headingSpreadDegrees, 2.5);
    });
  });

  group('on-device store', () {
    test('round trips the new fields', () async {
      final store = await _store(const {});
      store.saveCapturedMemories([
        _captured(altitudeAccuracy: 4.5, headingSpread: 2.5),
      ]);
      await Future<void>.delayed(Duration.zero);

      final loaded = store.loadCapturedMemories().single.captureMetadata;
      expect(loaded.altitudeAccuracyMeters, 4.5);
      expect(loaded.headingSpreadDegrees, 2.5);
    });

    test('a record saved before the fields existed loads with them unknown',
        () async {
      final store = await _store(const {});
      store.saveCapturedMemories([_captured()]);
      await Future<void>.delayed(Duration.zero);

      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString('test.accuracy')!;
      final decoded = jsonDecode(raw) as List<Object?>;
      final metadata = (decoded.single as Map<String, Object?>)['captureMetadata']
          as Map<String, Object?>;
      expect(metadata.containsKey('altitudeAccuracyMeters'), isFalse);
      expect(metadata.containsKey('headingSpreadDegrees'), isFalse);

      final loaded = store.loadCapturedMemories().single.captureMetadata;
      expect(loaded.altitudeAccuracyMeters, isNull);
      expect(loaded.headingSpreadDegrees, isNull);
    });

    test('negative or non-numeric stored values load as unknown', () async {
      final store = await _store(const {});
      store.saveCapturedMemories([
        _captured(altitudeAccuracy: 4.5, headingSpread: 2.5),
      ]);
      await Future<void>.delayed(Duration.zero);
      final preferences = await SharedPreferences.getInstance();
      final decoded = jsonDecode(preferences.getString('test.accuracy')!)
          as List<Object?>;
      final metadata = (decoded.single as Map<String, Object?>)['captureMetadata']
          as Map<String, Object?>;
      metadata['altitudeAccuracyMeters'] = -3;
      metadata['headingSpreadDegrees'] = 'wide';
      await preferences.setString('test.accuracy', jsonEncode(decoded));

      final loaded = store.loadCapturedMemories().single.captureMetadata;
      expect(loaded.altitudeAccuracyMeters, isNull);
      expect(loaded.headingSpreadDegrees, isNull);
    });
  });

  group('sync payload', () {
    test('includes the new fields when known', () {
      final json = _payloadJson(
        _captured(altitudeAccuracy: 4.5, headingSpread: 2.5),
      );

      final location = json['location'] as Map<String, Object?>;
      final metadata = json['captureMetadata'] as Map<String, Object?>;
      expect(location['altitudeAccuracyMeters'], 4.5);
      expect(metadata['headingSpreadDegrees'], 2.5);
    });

    test('leaves them out when unknown, so older frames keep their payload',
        () {
      final json = _payloadJson(_captured());

      final location = json['location'] as Map<String, Object?>;
      final metadata = json['captureMetadata'] as Map<String, Object?>;
      expect(location.containsKey('altitudeAccuracyMeters'), isFalse);
      expect(metadata.containsKey('headingSpreadDegrees'), isFalse);
    });

    test('does not change the fingerprint of a frame without the fields', () {
      final plain = _payloadJson(_captured());
      final again = _payloadJson(_captured());

      expect(plain['payloadFingerprint'], again['payloadFingerprint']);
    });

    test('a frame with the fields has its own fingerprint', () {
      final plain = _payloadJson(_captured());
      final measured = _payloadJson(
        _captured(altitudeAccuracy: 4.5, headingSpread: 2.5),
      );

      expect(
        measured['payloadFingerprint'],
        isNot(plain['payloadFingerprint']),
      );
    });
  });
}
