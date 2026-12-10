part of '../anchor_memory.dart';

enum AnchorModerationStatus {
  approved,
  flagged,
  hidden;

  String get label {
    return switch (this) {
      AnchorModerationStatus.approved => 'Approved',
      AnchorModerationStatus.flagged => 'Flagged for review',
      AnchorModerationStatus.hidden => 'Hidden',
    };
  }
}

enum AnchorSyncStatus {
  queued,
  uploading,
  synced,
  failed;

  String get label {
    return switch (this) {
      AnchorSyncStatus.queued => 'Queued upload',
      AnchorSyncStatus.uploading => 'Uploading',
      AnchorSyncStatus.synced => 'Synced',
      AnchorSyncStatus.failed => 'Upload failed',
    };
  }
}

enum AnchorSyncReason {
  none,
  newCapture,
  metadataUpdate,

  /// The only changes waiting are ones the service takes (who the frame is
  /// shared with, where it hangs). They are sent, and the frame becomes synced
  /// when the service has them all.
  serverUpdate;

  String get label {
    return switch (this) {
      AnchorSyncReason.none => 'No local changes',
      AnchorSyncReason.newCapture => 'New memory upload',
      AnchorSyncReason.metadataUpdate => 'Metadata update',
      AnchorSyncReason.serverUpdate => 'Metadata update',
    };
  }

  /// An edit to a frame that already exists (as opposed to a new upload).
  bool get isUpdate =>
      this == AnchorSyncReason.metadataUpdate ||
      this == AnchorSyncReason.serverUpdate;

  /// The name sync payloads carry. A server update is a metadata update to
  /// anything reading the payload.
  String get payloadName => switch (this) {
        AnchorSyncReason.serverUpdate => AnchorSyncReason.metadataUpdate.name,
        _ => name,
      };
}
