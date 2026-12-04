import 'package:jejaku/features/camera/models/capture_minimap_dot.dart';

/// Which memories the capture minimap shows.
enum CaptureMinimapFilter {
  all,
  privateAnchors,
  publicAnchors,
  wallLinked,
  qualityIssues,
}

/// Labels and the keep-or-hide rule of each [CaptureMinimapFilter].
extension CaptureMinimapFilterDetails on CaptureMinimapFilter {
  /// Chip label.
  String get label {
    return switch (this) {
      CaptureMinimapFilter.all => 'All',
      CaptureMinimapFilter.publicAnchors => 'Public',
      CaptureMinimapFilter.privateAnchors => 'Private',
      CaptureMinimapFilter.wallLinked => 'Walls',
      CaptureMinimapFilter.qualityIssues => 'Quality',
    };
  }

  /// Whether [dot] stays on the minimap; [wallLinkedMemoryIds] are the
  /// memories shown on a virtual wall.
  bool matches(CaptureMinimapDot dot, Set<String> wallLinkedMemoryIds) {
    return switch (this) {
      CaptureMinimapFilter.all => true,
      CaptureMinimapFilter.publicAnchors => !dot.isPrivate,
      CaptureMinimapFilter.privateAnchors => dot.isPrivate,
      CaptureMinimapFilter.wallLinked =>
        wallLinkedMemoryIds.contains(dot.memoryId),
      CaptureMinimapFilter.qualityIssues => dot.hasRecordingQualityIssue,
    };
  }

  /// How many dots the filter keeps, worded for this filter.
  String countLabel(int count) {
    return switch (this) {
      CaptureMinimapFilter.all => '$count in range',
      CaptureMinimapFilter.publicAnchors => '$count public',
      CaptureMinimapFilter.privateAnchors => '$count private',
      CaptureMinimapFilter.wallLinked => '$count with walls',
      CaptureMinimapFilter.qualityIssues => '$count quality',
    };
  }
}
