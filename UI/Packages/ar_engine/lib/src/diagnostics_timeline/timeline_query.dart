part of '../ar_diagnostics_timeline.dart';

class ARDiagnosticsTimelineQuery {
  const ARDiagnosticsTimelineQuery({
    this.text,
    this.sessionId,
    this.source,
    this.type,
    this.severity,
    this.sessionlessOnly = false,
    this.unknownSeverityOnly = false,
    this.warningOnly = false,
    this.blockedOnly = false,
    this.recordedAtOrAfter,
    this.recordedBefore,
    this.limit,
    this.newestFirst = true,
  }) : assert(limit == null || limit >= 0, 'limit must not be negative');

  factory ARDiagnosticsTimelineQuery.fromMap(Map<dynamic, dynamic> map) =>
      ARDiagnosticsTimelineQuery(
        text: _nullableString(map['text']) ?? _nullableString(map['query']),
        sessionId: _nullableString(map['sessionId']),
        source: _nullableString(map['source']),
        type: _eventTypeFromName(_nullableString(map['type'])),
        severity: _severityFromName(_nullableString(map['severity'])),
        sessionlessOnly: _bool(map['sessionlessOnly'], false),
        unknownSeverityOnly: _bool(map['unknownSeverityOnly'], false),
        warningOnly: _bool(map['warningOnly'], false),
        blockedOnly: _bool(map['blockedOnly'], false),
        recordedAtOrAfter: _dateTime(map['recordedAtOrAfter']),
        recordedBefore: _dateTime(map['recordedBefore']),
        limit: _nonNegativeInt(map['limit']),
        newestFirst: _bool(map['newestFirst'], true),
      );

  final String? text;
  final String? sessionId;
  final String? source;
  final ARDiagnosticsTimelineEventType? type;
  final ARSessionHealthSeverity? severity;
  final bool sessionlessOnly;
  final bool unknownSeverityOnly;
  final bool warningOnly;
  final bool blockedOnly;
  final DateTime? recordedAtOrAfter;
  final DateTime? recordedBefore;
  final int? limit;
  final bool newestFirst;

  String? get normalizedText => _nullableTrimmedString(text);

  bool get hasText => normalizedText != null;

  bool get hasFilters =>
      hasText ||
      sessionId != null ||
      source != null ||
      type != null ||
      severity != null ||
      sessionlessOnly ||
      unknownSeverityOnly ||
      warningOnly ||
      blockedOnly ||
      recordedAtOrAfter != null ||
      recordedBefore != null ||
      limit != null;

  bool matches(ARDiagnosticsTimelineEvent event) {
    final activeText = normalizedText;
    if (activeText != null && !event.matchesQuery(activeText)) {
      return false;
    }
    if (sessionId != null && event.sessionId != sessionId) {
      return false;
    }
    if (sessionlessOnly && event.sessionId != null) {
      return false;
    }
    if (source != null && event.source != source) {
      return false;
    }
    if (type != null && event.type != type) {
      return false;
    }
    if (severity != null && event.severity != severity) {
      return false;
    }
    if (unknownSeverityOnly && event.severity != null) {
      return false;
    }
    if (warningOnly && !event.isWarning) {
      return false;
    }
    if (blockedOnly && !event.isBlocked) {
      return false;
    }
    final from = recordedAtOrAfter?.toUtc();
    if (from != null && event.recordedAt.toUtc().isBefore(from)) {
      return false;
    }
    final before = recordedBefore?.toUtc();
    if (before != null && !event.recordedAt.toUtc().isBefore(before)) {
      return false;
    }
    return true;
  }

  ARDiagnosticsTimelineQuery copyWith({
    Object? text = _timelineQueryUnset,
    Object? sessionId = _timelineQueryUnset,
    Object? source = _timelineQueryUnset,
    Object? type = _timelineQueryUnset,
    Object? severity = _timelineQueryUnset,
    bool? sessionlessOnly,
    bool? unknownSeverityOnly,
    bool? warningOnly,
    bool? blockedOnly,
    Object? recordedAtOrAfter = _timelineQueryUnset,
    Object? recordedBefore = _timelineQueryUnset,
    Object? limit = _timelineQueryUnset,
    bool? newestFirst,
  }) =>
      ARDiagnosticsTimelineQuery(
        text:
            identical(text, _timelineQueryUnset) ? this.text : text as String?,
        sessionId: identical(sessionId, _timelineQueryUnset)
            ? this.sessionId
            : sessionId as String?,
        source: identical(source, _timelineQueryUnset)
            ? this.source
            : source as String?,
        type: identical(type, _timelineQueryUnset)
            ? this.type
            : type as ARDiagnosticsTimelineEventType?,
        severity: identical(severity, _timelineQueryUnset)
            ? this.severity
            : severity as ARSessionHealthSeverity?,
        sessionlessOnly: sessionlessOnly ?? this.sessionlessOnly,
        unknownSeverityOnly: unknownSeverityOnly ?? this.unknownSeverityOnly,
        warningOnly: warningOnly ?? this.warningOnly,
        blockedOnly: blockedOnly ?? this.blockedOnly,
        recordedAtOrAfter: identical(
          recordedAtOrAfter,
          _timelineQueryUnset,
        )
            ? this.recordedAtOrAfter
            : recordedAtOrAfter as DateTime?,
        recordedBefore: identical(recordedBefore, _timelineQueryUnset)
            ? this.recordedBefore
            : recordedBefore as DateTime?,
        limit:
            identical(limit, _timelineQueryUnset) ? this.limit : limit as int?,
        newestFirst: newestFirst ?? this.newestFirst,
      );

  Map<String, Object?> toMap() => <String, Object?>{
        'text': normalizedText,
        'sessionId': sessionId,
        'source': source,
        'type': type?.name,
        'severity': severity?.name,
        'sessionlessOnly': sessionlessOnly,
        'unknownSeverityOnly': unknownSeverityOnly,
        'warningOnly': warningOnly,
        'blockedOnly': blockedOnly,
        'recordedAtOrAfter': recordedAtOrAfter?.toUtc().toIso8601String(),
        'recordedBefore': recordedBefore?.toUtc().toIso8601String(),
        'limit': limit,
        'newestFirst': newestFirst,
      };

  @override
  bool operator ==(Object other) =>
      other is ARDiagnosticsTimelineQuery &&
      normalizedText == other.normalizedText &&
      sessionId == other.sessionId &&
      source == other.source &&
      type == other.type &&
      severity == other.severity &&
      sessionlessOnly == other.sessionlessOnly &&
      unknownSeverityOnly == other.unknownSeverityOnly &&
      warningOnly == other.warningOnly &&
      blockedOnly == other.blockedOnly &&
      recordedAtOrAfter == other.recordedAtOrAfter &&
      recordedBefore == other.recordedBefore &&
      limit == other.limit &&
      newestFirst == other.newestFirst;

  @override
  int get hashCode => Object.hash(
        normalizedText,
        sessionId,
        source,
        type,
        severity,
        sessionlessOnly,
        unknownSeverityOnly,
        warningOnly,
        blockedOnly,
        recordedAtOrAfter,
        recordedBefore,
        limit,
        newestFirst,
      );

  @override
  String toString() => 'ARDiagnosticsTimelineQuery('
      'text:$text sessionId:$sessionId source:$source)';
}
