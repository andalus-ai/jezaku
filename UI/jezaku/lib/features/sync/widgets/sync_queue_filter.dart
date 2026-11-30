import 'package:jejaku/features/home/models/anchor_memory.dart';

/// Which slice of the pending sync work the queue screen shows.
enum SyncQueueFilter { all, uploads, media, metadata, quality }

/// Whether the memory's recording has a quality warning to review.
bool hasRecordingQualityIssue(AnchorMemory memory) {
  return memory.mediaAttachment?.recordingQualityWarningLabel != null;
}
