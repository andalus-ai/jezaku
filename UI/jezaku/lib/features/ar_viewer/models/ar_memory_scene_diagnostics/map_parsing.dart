part of '../ar_memory_scene_diagnostics.dart';

const Object _unset = Object();

DateTime? _dateTimeOrNull(Object? value) {
  if (value is! String || value.isEmpty) {
    return null;
  }
  return DateTime.parse(value).toUtc();
}

Duration? _durationOrNull(Object? value) {
  if (value is! num) {
    return null;
  }
  return Duration(milliseconds: value.toInt());
}

int _int(Map<dynamic, dynamic> map, String key) =>
    (map[key] as num?)?.toInt() ?? 0;

Set<String> _stringSet(Object? value) {
  if (value is! Iterable) {
    return const <String>{};
  }
  return Set<String>.unmodifiable(value.map((entry) => entry.toString()));
}

List<String> _sortedStrings(Iterable<String> values) {
  final sorted = values.toList()..sort();
  return List<String>.unmodifiable(sorted);
}

Map<String, String> _enumNameMap<K extends Enum>(Map<String, K> values) {
  final keys = values.keys.toList()..sort();
  return <String, String>{
    for (final key in keys) key: values[key]!.name,
  };
}

Map<String, ARMemoryCloudAnchorResolutionFailureReason>
    _resolutionFailureReasonsFromMap(Object? value) {
  if (value is! Map) {
    return const <String, ARMemoryCloudAnchorResolutionFailureReason>{};
  }
  final reasons = <String, ARMemoryCloudAnchorResolutionFailureReason>{};
  for (final entry in value.entries) {
    final name = entry.value;
    final reason = _resolutionFailureReasonFromName(
      name is String ? name : null,
    );
    if (reason != null) {
      reasons[entry.key.toString()] = reason;
    }
  }
  return Map<String, ARMemoryCloudAnchorResolutionFailureReason>.unmodifiable(
    reasons,
  );
}

Map<String, ARMemoryCloudAnchorHostingFailureReason>
    _hostingFailureReasonsFromMap(Object? value) {
  if (value is! Map) {
    return const <String, ARMemoryCloudAnchorHostingFailureReason>{};
  }
  final reasons = <String, ARMemoryCloudAnchorHostingFailureReason>{};
  for (final entry in value.entries) {
    final name = entry.value;
    final reason = _hostingFailureReasonFromName(
      name is String ? name : null,
    );
    if (reason != null) {
      reasons[entry.key.toString()] = reason;
    }
  }
  return Map<String, ARMemoryCloudAnchorHostingFailureReason>.unmodifiable(
    reasons,
  );
}

ARMemoryCloudAnchorResolutionFailureReason? _resolutionFailureReasonFromName(
  String? name,
) {
  if (name == null) {
    return null;
  }
  for (final reason in ARMemoryCloudAnchorResolutionFailureReason.values) {
    if (reason.name == name) {
      return reason;
    }
  }
  return null;
}

ARMemoryCloudAnchorHostingFailureReason? _hostingFailureReasonFromName(
  String? name,
) {
  if (name == null) {
    return null;
  }
  for (final reason in ARMemoryCloudAnchorHostingFailureReason.values) {
    if (reason.name == name) {
      return reason;
    }
  }
  return null;
}

ARSessionHealthSnapshot? _sessionHealthSnapshotFromMap(Object? value) {
  if (value is! Map) {
    return null;
  }
  return ARSessionHealthSnapshot.fromMap(Map<dynamic, dynamic>.from(value));
}

ARSessionHealthAssessment? _sessionHealthAssessmentFromMap(Object? value) {
  if (value is! Map) {
    return null;
  }
  return ARSessionHealthAssessment.fromMap(Map<dynamic, dynamic>.from(value));
}

ARDiagnosticsReport? _diagnosticsReportFromMap(Object? value) {
  return ARDiagnosticsReport.tryFromMap(value);
}

List<ARDiagnosticsReport> _diagnosticsReportListFromMap(Object? value) {
  if (value is! Iterable) {
    return const <ARDiagnosticsReport>[];
  }
  return _boundedSessionDiagnosticsReportHistory(
    value.map(ARDiagnosticsReport.tryFromMap).whereType<ARDiagnosticsReport>(),
  );
}

List<ARDiagnosticsReport> _boundedSessionDiagnosticsReportHistory(
  Iterable<ARDiagnosticsReport> reports, {
  ARDiagnosticsReport? report,
}) {
  final values = reports.toList();
  if (report != null) {
    values.removeWhere((existing) => existing == report);
    values.add(report);
  }
  final excess = values.length -
      ARMemorySceneDiagnostics.sessionDiagnosticsReportHistoryLimit;
  final bounded = excess > 0 ? values.skip(excess).toList() : values;
  return List<ARDiagnosticsReport>.unmodifiable(bounded);
}

ARSessionReadiness? _sessionReadinessFromMap(Object? value) {
  if (value is! Map) {
    return null;
  }
  return ARSessionReadiness.fromMap(Map<dynamic, dynamic>.from(value));
}

bool _setEquals<T>(Set<T> a, Set<T> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (final value in a) {
    if (!b.contains(value)) {
      return false;
    }
  }
  return true;
}

bool _mapEquals<K, V>(Map<K, V> a, Map<K, V> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (final key in a.keys) {
    if (!b.containsKey(key) || b[key] != a[key]) {
      return false;
    }
  }
  return true;
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var index = 0; index < a.length; index += 1) {
    if (a[index] != b[index]) {
      return false;
    }
  }
  return true;
}

int _setHash<T>(Set<T> values) {
  final sortedHashes = values.map((value) => value.hashCode).toList()..sort();
  return Object.hashAll(sortedHashes);
}

int _mapHash<K, V>(Map<K, V> values) {
  final sortedEntries = values.entries.toList()
    ..sort((a, b) => a.key.toString().compareTo(b.key.toString()));
  return Object.hashAll(
    sortedEntries.map((entry) => Object.hash(entry.key, entry.value)),
  );
}

String _formatDelay(Duration delay) {
  if (delay.inMinutes >= 1) {
    return '${delay.inMinutes}m';
  }
  return '${delay.inSeconds}s';
}

String _formatUtcDateTime(DateTime value) {
  final utc = value.toUtc();
  final year = utc.year.toString().padLeft(4, '0');
  final month = utc.month.toString().padLeft(2, '0');
  final day = utc.day.toString().padLeft(2, '0');
  final hour = utc.hour.toString().padLeft(2, '0');
  final minute = utc.minute.toString().padLeft(2, '0');
  return '$year-$month-$day $hour:$minute UTC';
}

String _nativeSceneFailureMessage(Object error) {
  final message = error.toString().trim();
  if (message.isEmpty) {
    return 'Unknown native scene sync error';
  }
  return message.length <= 160 ? message : '${message.substring(0, 157)}...';
}

String _resolutionFailureReasonLabel(
  ARMemoryCloudAnchorResolutionFailureReason reason,
) {
  return switch (reason) {
    ARMemoryCloudAnchorResolutionFailureReason.expired =>
      'Cloud anchor expired',
    ARMemoryCloudAnchorResolutionFailureReason.resolveReturnedNull =>
      'Cloud anchor resolve returned no anchor',
    ARMemoryCloudAnchorResolutionFailureReason.nativeError =>
      'Native cloud anchor resolve failed',
    ARMemoryCloudAnchorResolutionFailureReason.unsupportedCapability =>
      'Cloud anchors unsupported',
  };
}

String _hostingFailureReasonLabel(
  ARMemoryCloudAnchorHostingFailureReason reason,
) {
  return switch (reason) {
    ARMemoryCloudAnchorHostingFailureReason.hostReturnedNull =>
      'Cloud anchor host returned no record',
    ARMemoryCloudAnchorHostingFailureReason.nativeError =>
      'Native cloud anchor host failed',
    ARMemoryCloudAnchorHostingFailureReason.unsupportedCapability =>
      'Cloud anchor hosting unsupported',
  };
}
