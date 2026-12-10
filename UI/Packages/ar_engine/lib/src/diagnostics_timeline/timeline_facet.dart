part of '../ar_diagnostics_timeline.dart';

class ARDiagnosticsTimelineFacet {
  const ARDiagnosticsTimelineFacet({
    required this.kind,
    required this.value,
    required this.label,
    required this.count,
    required this.query,
  }) : assert(count >= 0, 'count must not be negative');

  factory ARDiagnosticsTimelineFacet.fromMap(Map<dynamic, dynamic> map) {
    final queryMap = map['query'];
    final value = _string(map['value'], '');
    return ARDiagnosticsTimelineFacet(
      kind: _facetKindFromName(_nullableString(map['kind'])) ??
          ARDiagnosticsTimelineFacetKind.source,
      value: value,
      label: _string(map['label'], value),
      count: _nonNegativeInt(map['count']) ?? 0,
      query: queryMap is Map
          ? ARDiagnosticsTimelineQuery.fromMap(queryMap)
          : const ARDiagnosticsTimelineQuery(),
    );
  }

  final ARDiagnosticsTimelineFacetKind kind;
  final String value;
  final String label;
  final int count;
  final ARDiagnosticsTimelineQuery query;

  String get kindLabel => _facetKindLabel(kind);

  String get countLabel => '$label ($count)';

  List<String> get searchLabels => List<String>.unmodifiable(
        _uniqueLabels(<String?>[
          kindLabel,
          value,
          label,
          countLabel,
        ]),
      );

  String get searchLabel => _searchLabel(searchLabels);

  bool matchesQuery(String query) => _matchesSearchLabel(searchLabel, query);

  Map<String, Object?> toMap() => <String, Object?>{
        'kind': kind.name,
        'value': value,
        'label': label,
        'count': count,
        'query': query.toMap(),
      };

  @override
  bool operator ==(Object other) =>
      other is ARDiagnosticsTimelineFacet &&
      kind == other.kind &&
      value == other.value &&
      label == other.label &&
      count == other.count &&
      query == other.query;

  @override
  int get hashCode => Object.hash(kind, value, label, count, query);

  @override
  String toString() => 'ARDiagnosticsTimelineFacet('
      'kind:${kind.name} label:$label count:$count)';
}
