part of '../anchor_memory.dart';

String _basename(String path) {
  final normalized = path.split('?').first;
  final parts = normalized.split(RegExp(r'[/\\]'));
  return parts.isEmpty ? normalized : parts.last;
}

String _formatMeters(double value) {
  return value.toStringAsFixed(2);
}

Map<String, Object?>? _copyJsonMap(Map<String, Object?>? source) {
  if (source == null) {
    return null;
  }
  return Map<String, Object?>.unmodifiable(
    source.map(
      (key, value) => MapEntry<String, Object?>(
        key,
        _copyJsonValue(value),
      ),
    ),
  );
}

Object? _copyJsonValue(Object? value) {
  if (value == null || value is String || value is num || value is bool) {
    return value;
  }
  if (value is DateTime) {
    return value.toUtc().toIso8601String();
  }
  if (value is Map) {
    return Map<String, Object?>.unmodifiable({
      for (final entry in value.entries)
        entry.key.toString(): _copyJsonValue(entry.value),
    });
  }
  if (value is Iterable) {
    return List<Object?>.unmodifiable(value.map(_copyJsonValue));
  }
  return value.toString();
}

String _formatBytes(int byteCount) {
  if (byteCount < 1024) {
    return '$byteCount B';
  }
  final kib = byteCount / 1024;
  if (kib < 1024) {
    return '${kib.toStringAsFixed(1)} KB';
  }
  return '${(kib / 1024).toStringAsFixed(1)} MB';
}

String _formatCaptureTime(DateTime timestamp) {
  final local = timestamp.toLocal();
  return '${_twoDigits(local.hour)}:${_twoDigits(local.minute)}';
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');
