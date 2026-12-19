import 'package:jejaku/features/home/models/anchor_memory.dart';

/// The filter chips above the Home memory list.
enum HomeFilter {
  nearby,
  ar,
  media,
  private,
  walls,
  needsCalibration;

  /// The memories this filter keeps, in their original order. [nearby] keeps
  /// everything the list already holds; [wallLinkedMemoryIds] are the ids of
  /// memories that sit on a virtual wall.
  List<AnchorMemory> apply(
    List<AnchorMemory> anchors,
    Set<String> wallLinkedMemoryIds,
  ) {
    return switch (this) {
      HomeFilter.nearby => anchors,
      HomeFilter.ar =>
        anchors.where((anchor) => anchor.hasArExperience).toList(),
      HomeFilter.media =>
        anchors.where((anchor) => anchor.hasMediaAttachment).toList(),
      HomeFilter.private =>
        anchors.where((anchor) => anchor.isPrivate).toList(),
      HomeFilter.walls => anchors
          .where((anchor) => wallLinkedMemoryIds.contains(anchor.id))
          .toList(),
      HomeFilter.needsCalibration =>
        anchors.where((anchor) => anchor.needsCalibrationReview).toList(),
    };
  }
}
