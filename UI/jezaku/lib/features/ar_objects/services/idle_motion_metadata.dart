import 'package:ar_engine/ar_engine.dart';

/// Metadata key an object carries to ask for idle motion.
///
/// Either a bare kind (`"bob"`) or an object:
/// `{"kind": "spin", "periodSeconds": 12}`,
/// `{"kind": "bob", "periodSeconds": 1.5, "heightMeters": 0.05}`,
/// `{"kind": "breathe", "fraction": 0.05}`.
const String idleMotionMetadataKey = 'idleMotion';

/// Reads the idle motion an object asks for, or null for none.
///
/// Tolerant by design: metadata comes from the server and from older clients,
/// so anything that is not understood means "no motion", never an error. The
/// numbers are clamped by [ARIdleMotion] to a calm range.
ARIdleMotion? idleMotionFromMetadata(Map<String, Object?> metadata) {
  final raw = metadata[idleMotionMetadataKey];
  if (raw is String) {
    return _build(raw, const <String, Object?>{});
  }
  if (raw is Map) {
    final fields = <String, Object?>{
      for (final entry in raw.entries)
        if (entry.key is String) entry.key as String: entry.value,
    };
    final kind = fields['kind'];
    return kind is String ? _build(kind, fields) : null;
  }
  return null;
}

ARIdleMotion? _build(String kind, Map<String, Object?> fields) {
  switch (kind.trim().toLowerCase()) {
    case 'spin':
      return ARIdleMotion.spin(
        periodSeconds: _number(fields['periodSeconds']) ?? 8,
      );
    case 'bob':
      return ARIdleMotion.bob(
        periodSeconds: _number(fields['periodSeconds']) ?? 1.2,
        heightMeters: _number(fields['heightMeters']) ?? 0.03,
      );
    case 'breathe':
      return ARIdleMotion.breathe(
        periodSeconds: _number(fields['periodSeconds']) ?? 1.5,
        fraction: _number(fields['fraction']) ?? 0.04,
      );
  }
  return null;
}

double? _number(Object? value) {
  if (value is num && value.isFinite) {
    return value.toDouble();
  }
  return null;
}
