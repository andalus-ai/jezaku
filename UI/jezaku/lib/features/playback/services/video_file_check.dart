import 'dart:io';

import 'package:jejaku/features/playback/models/playback_state.dart';

/// Reads just enough of a file to decide whether it is worth handing to a
/// video decoder. A seam so the check runs in tests without real files.
abstract interface class VideoFileProbe {
  /// Size in bytes, or null when the file does not exist or cannot be read.
  Future<int?> length(String path);

  /// Up to [count] bytes from the start of the file. Empty when unreadable.
  Future<List<int>> readHead(String path, int count);
}

class IoVideoFileProbe implements VideoFileProbe {
  const IoVideoFileProbe();

  @override
  Future<int?> length(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) {
        return null;
      }
      return await file.length();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<List<int>> readHead(String path, int count) async {
    RandomAccessFile? handle;
    try {
      handle = await File(path).open();
      return await handle.read(count);
    } on FileSystemException {
      return const <int>[];
    } finally {
      await handle?.close();
    }
  }
}

/// Why a recording was rejected before playback, or [ok].
enum VideoFileVerdict { ok, missing, empty, unsupportedContainer }

extension VideoFileVerdictFailure on VideoFileVerdict {
  /// The failure to show for this verdict. Null for [VideoFileVerdict.ok].
  PlaybackFailure? get failure => switch (this) {
        VideoFileVerdict.ok => null,
        VideoFileVerdict.missing ||
        VideoFileVerdict.empty =>
          PlaybackFailure.missingFile,
        VideoFileVerdict.unsupportedContainer =>
          PlaybackFailure.unsupportedFormat,
      };
}

/// Checks that [path] exists, has content and starts like an MP4 / QuickTime
/// file (an ISO base media `ftyp` box at byte 4), which is what the native
/// recorders write. A file that fails here would only give the decoder a
/// vague error, so it gets a precise one instead.
Future<VideoFileVerdict> checkVideoFile(
  String path, {
  VideoFileProbe probe = const IoVideoFileProbe(),
}) async {
  final length = await probe.length(path);
  if (length == null) {
    return VideoFileVerdict.missing;
  }
  if (length == 0) {
    return VideoFileVerdict.empty;
  }
  final head = await probe.readHead(path, 12);
  if (head.length < 8 ||
      head[4] != 0x66 || // f
      head[5] != 0x74 || // t
      head[6] != 0x79 || // y
      head[7] != 0x70) {
    // p
    return VideoFileVerdict.unsupportedContainer;
  }
  return VideoFileVerdict.ok;
}
