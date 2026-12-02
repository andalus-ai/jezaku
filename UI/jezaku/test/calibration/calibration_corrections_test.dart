import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/calibration/services/calibration_corrections.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/states/anchor_providers.dart';

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        nearbyAnchorsProvider.overrideWith(
          () => _SeededAnchors([
            _memory('gps', gpsAccuracy: 12),
            _memory('compass', heading: double.nan),
            _memory('tilt', pitch: 15),
            _memory('aligned'),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
  });

  AnchorMemory byId(String id) {
    return container
        .read(nearbyAnchorsProvider)
        .firstWhere((memory) => memory.id == id);
  }

  List<String> queueIds() {
    return [
      for (final memory in container.read(calibrationReviewMemoriesProvider))
        memory.id,
    ];
  }

  test('queue holds only the anchors with a placement issue', () {
    expect(queueIds(), unorderedEquals(['gps', 'compass', 'tilt']));
  });

  test('applies each suggested correction and can restore the previous ones',
      () {
    final queue = container.read(calibrationReviewMemoriesProvider);
    final before = {
      for (final memory in queue) memory.id: memory.captureMetadata,
    };

    final undo = applySuggestedCorrections(
      container.read(nearbyAnchorsProvider.notifier),
      queue,
    );

    for (final memory in queue) {
      final suggestion = before[memory.id]!.suggestedCorrection;
      final metadata = byId(memory.id).captureMetadata;
      expect(metadata.correctionEastMeters, suggestion.eastMeters);
      expect(metadata.correctionNorthMeters, suggestion.northMeters);
      expect(metadata.correctionUpMeters, suggestion.upMeters);
      expect(metadata.manualCorrectionSavedAt, isNotNull);
    }
    // Corrected anchors leave the review queue.
    expect(queueIds(), isEmpty);

    undo();

    for (final memory in queue) {
      final metadata = byId(memory.id).captureMetadata;
      final previous = before[memory.id]!;
      expect(metadata.correctionEastMeters, previous.correctionEastMeters);
      expect(metadata.correctionNorthMeters, previous.correctionNorthMeters);
      expect(metadata.correctionUpMeters, previous.correctionUpMeters);
      expect(metadata.manualCorrectionSavedAt, isNull);
      expect(metadata.anchorType, previous.anchorType);
    }
    expect(queueIds(), unorderedEquals(['gps', 'compass', 'tilt']));
  });

  test('only touches the anchors it was given', () {
    applySuggestedCorrections(
      container.read(nearbyAnchorsProvider.notifier),
      [byId('gps')],
    );

    expect(byId('gps').captureMetadata.hasManualCorrection, isTrue);
    expect(byId('compass').captureMetadata.hasManualCorrection, isFalse);
    expect(byId('tilt').captureMetadata.hasManualCorrection, isFalse);
    expect(byId('aligned').captureMetadata.hasManualCorrection, isFalse);
  });

  test('restoring keeps an earlier manual correction and its saved time', () {
    final controller = container.read(nearbyAnchorsProvider.notifier);
    final savedAt = DateTime(2026, 5, 30, 15, 45);
    controller.updateManualCorrection(
      memoryId: 'gps',
      eastMeters: 0.5,
      northMeters: 0.5,
      upMeters: 0,
      correctedAt: savedAt,
    );
    final corrected = byId('gps');

    final undo = applySuggestedCorrections(controller, [corrected]);
    undo();

    final metadata = byId('gps').captureMetadata;
    expect(metadata.correctionEastMeters, 0.5);
    expect(metadata.correctionNorthMeters, 0.5);
    expect(metadata.manualCorrectionSavedAt, savedAt);
    expect(metadata.anchorType, corrected.captureMetadata.anchorType);
  });
}

/// The anchor controller with a fixed starting list instead of the sample
/// data, so the review queue holds known anchors.
class _SeededAnchors extends AnchorMemoryController {
  _SeededAnchors(this._memories);

  final List<AnchorMemory> _memories;

  @override
  List<AnchorMemory> build() => _memories;
}

AnchorMemory _memory(
  String id, {
  double gpsAccuracy = 3.2,
  double heading = 245,
  double pitch = 0,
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
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: 714.2,
      headingDegrees: heading,
      pitchDegrees: pitch,
      rollDegrees: 0,
      gpsAccuracyMeters: gpsAccuracy,
      anchorType: 'Hybrid geo/orientation',
      captureSource: 'GPS + compass + gyro',
    ),
  );
}
