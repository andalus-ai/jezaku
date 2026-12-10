part of '../ar_diagnostics_timeline.dart';

enum ARSessionLifecycleEventKind {
  sessionStarted,
  sessionPaused,
  sessionResumed,
  sessionInterrupted,
  sessionEnded,
  permissionDenied,
  configurationChanged,
  configurationDowngraded,
  nativeError,
  anchorPlaced,
  anchorRemoved,
  custom,
}

class ARSessionLifecycleEvent {
  ARSessionLifecycleEvent({
    required this.kind,
    required this.occurredAt,
    required this.summaryLabel,
    this.source = 'session_lifecycle',
    this.sessionId,
    this.detailLabel,
    this.severity,
    this.code,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) : metadata = Map<String, Object?>.unmodifiable(_jsonMap(metadata));

  factory ARSessionLifecycleEvent.create({
    required ARSessionLifecycleEventKind kind,
    DateTime? occurredAt,
    String source = 'session_lifecycle',
    String? sessionId,
    String? summaryLabel,
    String? detailLabel,
    ARSessionHealthSeverity? severity,
    String? code,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) =>
      ARSessionLifecycleEvent(
        kind: kind,
        occurredAt: (occurredAt ?? DateTime.now().toUtc()).toUtc(),
        source: source,
        sessionId: sessionId,
        summaryLabel: summaryLabel ?? _defaultLifecycleSummaryLabel(kind),
        detailLabel: detailLabel,
        severity: severity,
        code: code,
        metadata: metadata,
      );

  factory ARSessionLifecycleEvent.fromMap(Map<dynamic, dynamic> map) =>
      ARSessionLifecycleEvent(
        kind: _lifecycleKindFromName(_nullableString(map['kind'])) ??
            ARSessionLifecycleEventKind.custom,
        occurredAt: _dateTime(map['occurredAt']) ??
            _dateTime(map['recordedAt']) ??
            ARCaptureDiagnostics.unknownCapturedAt,
        source: _string(map['source'], 'session_lifecycle'),
        sessionId: _nullableString(map['sessionId']),
        summaryLabel: _string(
          map['summaryLabel'],
          _defaultLifecycleSummaryLabel(
            _lifecycleKindFromName(_nullableString(map['kind'])) ??
                ARSessionLifecycleEventKind.custom,
          ),
        ),
        detailLabel: _nullableString(map['detailLabel']),
        severity: _severityFromName(_nullableString(map['severity'])),
        code: _nullableString(map['code']),
        metadata: _objectMap(map['metadata']),
      );

  static ARSessionLifecycleEvent? tryFromMap(Object? value) {
    if (value is! Map) {
      return null;
    }
    try {
      return ARSessionLifecycleEvent.fromMap(value);
    } on Object {
      return null;
    }
  }

  final ARSessionLifecycleEventKind kind;
  final DateTime occurredAt;
  final String source;
  final String? sessionId;
  final String summaryLabel;
  final String? detailLabel;
  final ARSessionHealthSeverity? severity;
  final String? code;
  final Map<String, Object?> metadata;

  String get kindLabel => _lifecycleKindLabel(kind);

  String? get severityLabel =>
      severity == null ? null : _severityLabel(severity!);

  List<String> get metadataLabels => List<String>.unmodifiable(
        _uniqueLabels(<String?>[
          kindLabel,
          summaryLabel,
          detailLabel,
          severityLabel,
          code,
          ...metadata.entries.map(_metadataEntryLabel),
        ]),
      );

  Map<String, Object?> toMap() => <String, Object?>{
        'kind': kind.name,
        'occurredAt': occurredAt.toUtc().toIso8601String(),
        'source': source,
        'sessionId': sessionId,
        'summaryLabel': summaryLabel,
        'detailLabel': detailLabel,
        'severity': severity?.name,
        'code': code,
        'metadata': metadata,
      };

  @override
  bool operator ==(Object other) =>
      other is ARSessionLifecycleEvent &&
      kind == other.kind &&
      occurredAt == other.occurredAt &&
      source == other.source &&
      sessionId == other.sessionId &&
      summaryLabel == other.summaryLabel &&
      detailLabel == other.detailLabel &&
      severity == other.severity &&
      code == other.code &&
      _deepEquality.equals(metadata, other.metadata);

  @override
  int get hashCode => Object.hash(
        kind,
        occurredAt,
        source,
        sessionId,
        summaryLabel,
        detailLabel,
        severity,
        code,
        _deepEquality.hash(metadata),
      );

  @override
  String toString() => 'ARSessionLifecycleEvent('
      'kind:${kind.name} source:$source summary:$summaryLabel)';
}
