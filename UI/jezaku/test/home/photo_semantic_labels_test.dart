import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:jejaku/features/home/widgets/memory_preview.dart';
import 'package:material_ui/material_ui.dart';

const _onePixelPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

AnchorMemory _memory({String title = 'Old town frame'}) {
  return AnchorMemory(
    id: 'photo-1',
    title: title,
    caption: '',
    distanceLabel: '12 m',
    capturedAgo: 'today',
    locationLabel: 'Bandung',
    latitude: -6.9,
    longitude: 107.6,
    reactions: 0,
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: 700,
      headingDegrees: 0,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: 3,
      anchorType: 'geospatial',
      captureSource: 'test',
    ),
  );
}

void main() {
  group('AnchorMemory.photoSemanticLabel', () {
    test('names the photo after the frame title', () {
      expect(_memory().photoSemanticLabel, 'Photo: Old town frame');
    });

    test('trims the title and falls back when it is blank', () {
      expect(_memory(title: '  Gate  ').photoSemanticLabel, 'Photo: Gate');
      expect(_memory(title: '   ').photoSemanticLabel, 'Memory photo');
      expect(_memory(title: '').photoSemanticLabel, 'Memory photo');
    });
  });

  testWidgets('MemoryPreview announces the photo to screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final attachment = AnchorMediaAttachment(
      type: AnchorMediaType.arSnapshot,
      bytes: base64Decode(_onePixelPng),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MemoryPreview(
            memory: _memory(),
            resolvedMedia: AnchorResolvedMedia(attachment: attachment),
          ),
        ),
      ),
    );

    expect(
        find.bySemanticsLabel(RegExp('Photo: Old town frame')),
        findsWidgets,
      );
    handle.dispose();
  });
}
