import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/states/anchor_providers.dart';

/// Puts every anchor of an applied correction batch back as it was.
typedef CalibrationUndo = void Function();

/// Saves the suggested correction of each of [memories] as its manual
/// correction and returns a function that restores the corrections the
/// anchors had before, including their saved time and anchor type.
///
/// The previous values are captured before anything is written, so undoing
/// never depends on what the queue looks like afterwards.
CalibrationUndo applySuggestedCorrections(
  AnchorMemoryController controller,
  List<AnchorMemory> memories,
) {
  final previousMetadataById = <String, AnchorCaptureMetadata>{
    for (final memory in memories) memory.id: memory.captureMetadata,
  };

  for (final memory in memories) {
    final suggestion = memory.captureMetadata.suggestedCorrection;
    controller.updateManualCorrection(
      memoryId: memory.id,
      eastMeters: suggestion.eastMeters,
      northMeters: suggestion.northMeters,
      upMeters: suggestion.upMeters,
    );
  }

  return () {
    for (final memory in memories) {
      final previousMetadata = previousMetadataById[memory.id]!;
      controller.updateManualCorrection(
        memoryId: memory.id,
        eastMeters: previousMetadata.correctionEastMeters,
        northMeters: previousMetadata.correctionNorthMeters,
        upMeters: previousMetadata.correctionUpMeters,
        correctedAt: previousMetadata.manualCorrectionSavedAt,
        anchorType: previousMetadata.anchorType,
      );
    }
  };
}
