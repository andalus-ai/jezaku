part of '../ar_diagnostics_timeline.dart';

DateTime _diagnosticsLifecycleEventTime(ARCaptureDiagnostics diagnostics) {
  if (diagnostics.hasValidCapturedAt) {
    return diagnostics.capturedAt;
  }
  return diagnostics.sessionStartedAt ?? diagnostics.capturedAt;
}

ARSessionHealthAssessment? _healthAssessment(Object? value) {
  if (value is! Map) {
    return null;
  }
  try {
    return ARSessionHealthAssessment.fromMap(
      Map<dynamic, dynamic>.from(value),
    );
  } on Object {
    return null;
  }
}

DateTime? _dateTime(Object? value) {
  if (value is DateTime) {
    return value.toUtc();
  }
  if (value is String) {
    return DateTime.tryParse(value)?.toUtc();
  }
  return null;
}

String _string(Object? value, String fallback) =>
    value is String && value.isNotEmpty ? value : fallback;

String? _nullableString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

String? _nullableTrimmedString(Object? value) {
  if (value is! String) {
    return null;
  }
  final normalized = value.trim();
  return normalized.isEmpty ? null : normalized;
}

int _positiveInt(Object? value, int fallback) =>
    value is int && value > 0 ? value : fallback;

String _defaultSummaryLabel(ARDiagnosticsTimelineEventType type) =>
    switch (type) {
      ARDiagnosticsTimelineEventType.sessionHealth => 'AR session health',
      ARDiagnosticsTimelineEventType.captureDiagnostics =>
        'AR capture diagnostics',
      ARDiagnosticsTimelineEventType.sessionLifecycle => 'AR session lifecycle',
    };

Iterable<String> _uniqueLabels(Iterable<String?> labels) sync* {
  final seen = <String>{};
  for (final label in labels) {
    final normalized = label?.trim();
    if (normalized == null || normalized.isEmpty) {
      continue;
    }
    if (seen.add(normalized.toLowerCase())) {
      yield normalized;
    }
  }
}

String _searchLabel(Iterable<String> labels) =>
    labels.map((label) => label.toLowerCase()).join(' ');

bool _matchesSearchLabel(String searchLabel, String query) {
  final terms = query
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((term) => term.isNotEmpty)
      .toList();
  if (terms.isEmpty) {
    return false;
  }
  return terms.every(searchLabel.contains);
}

ARDiagnosticsTimelineEvent? _latestEventWhere(
  Iterable<ARDiagnosticsTimelineEvent> events,
  bool Function(ARDiagnosticsTimelineEvent event) test,
) {
  ARDiagnosticsTimelineEvent? latest;
  for (final event in events) {
    if (!test(event)) {
      continue;
    }
    if (latest == null ||
        !event.recordedAt.toUtc().isBefore(latest.recordedAt.toUtc())) {
      latest = event;
    }
  }
  return latest;
}

bool _listEquals<T>(List<T> left, List<T> right) {
  if (identical(left, right)) {
    return true;
  }
  if (left.length != right.length) {
    return false;
  }
  for (var index = 0; index < left.length; index += 1) {
    if (left[index] != right[index]) {
      return false;
    }
  }
  return true;
}

class _IndexedTimelineEvent {
  const _IndexedTimelineEvent(this.event, this.index);

  final ARDiagnosticsTimelineEvent event;
  final int index;
}

int _compareIndexedTimelineEvents(
  _IndexedTimelineEvent left,
  _IndexedTimelineEvent right,
) {
  final recordedAtComparison =
      left.event.recordedAt.toUtc().compareTo(right.event.recordedAt.toUtc());
  if (recordedAtComparison != 0) {
    return recordedAtComparison;
  }
  return left.index.compareTo(right.index);
}

int _mergedTimelineCapacity(List<ARDiagnosticsTimeline> timelines) {
  final capacity = timelines.fold<int>(
    0,
    (total, timeline) => total + timeline.capacity,
  );
  return capacity > 0 ? capacity : 32;
}

Map<K, int> _countBy<K>(
  Iterable<ARDiagnosticsTimelineEvent> events,
  K Function(ARDiagnosticsTimelineEvent event) keyOf,
) {
  final counts = <K, int>{};
  for (final event in events) {
    final key = keyOf(event);
    counts[key] = (counts[key] ?? 0) + 1;
  }
  return Map<K, int>.unmodifiable(counts);
}

Map<K, int> _countByOptional<K extends Object>(
  Iterable<ARDiagnosticsTimelineEvent> events,
  K? Function(ARDiagnosticsTimelineEvent event) keyOf,
) {
  final counts = <K, int>{};
  for (final event in events) {
    final key = keyOf(event);
    if (key == null) {
      continue;
    }
    counts[key] = (counts[key] ?? 0) + 1;
  }
  return Map<K, int>.unmodifiable(counts);
}

List<String> _countLabels<K>(
  Map<K, int> counts,
  String Function(K key) labelOf, {
  required int limit,
}) =>
    List<String>.unmodifiable(
      counts.entries
          .take(limit)
          .map((entry) => '${labelOf(entry.key)} (${entry.value})'),
    );

Map<String, int> _stringKeyedCountMap<K>(
  Map<K, int> counts,
  String Function(K key) keyOf,
) =>
    Map<String, int>.unmodifiable(
      <String, int>{
        for (final entry in counts.entries) keyOf(entry.key): entry.value,
      },
    );

Map<dynamic, dynamic>? _map(Object? value) =>
    value is Map ? Map<dynamic, dynamic>.from(value) : null;

Map<String, Object?> _objectMap(Object? value) {
  final map = _map(value);
  return map == null ? const <String, Object?>{} : _jsonMap(map);
}

Map<String, Object?> _jsonMap(Map<dynamic, dynamic> value) => <String, Object?>{
      for (final entry in value.entries)
        entry.key.toString(): _jsonValue(entry.value),
    };

Object? _jsonValue(Object? value) {
  if (value == null || value is num || value is bool || value is String) {
    return value;
  }
  if (value is DateTime) {
    return value.toUtc().toIso8601String();
  }
  if (value is Map) {
    return _jsonMap(value);
  }
  if (value is Iterable) {
    return List<Object?>.unmodifiable(value.map(_jsonValue));
  }
  return value.toString();
}

String _metadataEntryLabel(MapEntry<String, Object?> entry) {
  final value = entry.value;
  if (value == null) {
    return entry.key;
  }
  if (value is Iterable || value is Map) {
    return entry.key;
  }
  return '${entry.key}: $value';
}

bool _bool(Object? value, bool fallback) {
  if (value is bool) {
    return value;
  }
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'true') {
      return true;
    }
    if (normalized == 'false') {
      return false;
    }
  }
  return fallback;
}

int? _nonNegativeInt(Object? value) =>
    value is int && value >= 0 ? value : null;
