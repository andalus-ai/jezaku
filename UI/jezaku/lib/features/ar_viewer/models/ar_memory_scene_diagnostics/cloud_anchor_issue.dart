part of '../ar_memory_scene_diagnostics.dart';

class ARMemoryCloudAnchorIssue {
  const ARMemoryCloudAnchorIssue({
    required this.memoryId,
    required this.title,
    required this.reasonLabel,
    required this.actionLabel,
  });

  final String memoryId;
  final String title;
  final String reasonLabel;
  final String actionLabel;
}
