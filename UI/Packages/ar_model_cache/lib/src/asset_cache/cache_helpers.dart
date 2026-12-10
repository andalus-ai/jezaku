part of '../ar_model_asset_cache.dart';

ARModelAssetCacheStats _statsFor(Iterable<_CacheEntry> entries) {
  var entryCount = 0;
  var byteLength = 0;
  for (final entry in entries) {
    entryCount += 1;
    byteLength += entry.byteLength;
  }
  return ARModelAssetCacheStats(
    entryCount: entryCount,
    byteLength: byteLength,
  );
}

int _byteLengthFor(Iterable<_CacheEntry> entries) {
  var byteLength = 0;
  for (final entry in entries) {
    byteLength += entry.byteLength;
  }
  return byteLength;
}

Future<List<_CacheEntry>> _deleteEntries(Iterable<_CacheEntry> entries) async {
  final removed = <_CacheEntry>[];
  final seenPaths = <String>{};
  for (final entry in entries) {
    if (!seenPaths.add(entry.path)) {
      continue;
    }
    try {
      if (await entry.file.exists()) {
        await entry.file.delete();
        removed.add(entry);
      }
      await _deleteManifest(entry.manifestPath);
    } on PathNotFoundException {
      // Another cache operation may have cleared the directory first.
    }
  }
  return removed;
}

Future<void> _deleteManifest(String path) async {
  await _deleteManifestIfExists(path);
}

Future<void> _writeBytesAtomically(File target, List<int> bytes) async {
  final temp = File(_temporaryCachePathFor(target.path));
  try {
    await target.parent.create(recursive: true);
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(target.path);
  } on Object {
    await _deleteFileIfExists(temp.path);
    rethrow;
  }
}

Future<void> _writeStringAtomically(File target, String contents) async {
  final temp = File(_temporaryCachePathFor(target.path));
  try {
    await target.parent.create(recursive: true);
    await temp.writeAsString(contents, flush: true);
    await temp.rename(target.path);
  } on Object {
    await _deleteFileIfExists(temp.path);
    rethrow;
  }
}

var _atomicWriteSequence = 0;

String _temporaryCachePathFor(String targetPath) {
  _atomicWriteSequence += 1;
  return '$targetPath.tmp.$_atomicWriteSequence';
}

Future<bool> _deleteManifestIfExists(String path) async {
  return _deleteFileIfExists(path);
}

Future<bool> _deleteFileIfExists(String path) async {
  try {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
      return true;
    }
  } on PathNotFoundException {
    // Manifest is already gone.
  }
  return false;
}

void _validatePrunePolicy(ARModelAssetCachePrunePolicy policy) {
  final maxAge = policy.maxAge;
  if (maxAge != null && maxAge.isNegative) {
    throw ArgumentError.value(
      maxAge,
      'policy.maxAge',
      'Must not be negative.',
    );
  }
}

void _validateFreshnessPolicy(ARModelAssetCacheFreshnessPolicy policy) {
  final networkMaxAge = policy.networkMaxAge;
  if (networkMaxAge != null && networkMaxAge.isNegative) {
    throw ArgumentError.value(
      networkMaxAge,
      'policy.networkMaxAge',
      'Must not be negative.',
    );
  }
}

void _validateTemporaryFileCleanupAge(Duration minimumAge) {
  if (minimumAge.isNegative) {
    throw ArgumentError.value(
      minimumAge,
      'minimumAge',
      'Must not be negative.',
    );
  }
}

bool _isSupportedManifestFormat(String format) {
  final normalized = format.trim().toLowerCase();
  if (normalized == ARModelFormat.custom.name) {
    return false;
  }
  return ARModelFormat.values.any((value) => value.name == normalized);
}

bool _hasRepairableEntryIntegrityIssue(
  ARModelAssetCacheIntegrityReport report,
  String cacheKey,
) {
  return report.issues.any((issue) {
    return issue.cacheKey == cacheKey &&
        _isRepairableEntryIntegrityIssue(issue.code);
  });
}

bool _hasOrphanManifestIssue(
  ARModelAssetCacheIntegrityReport report,
  String cacheKey,
  String manifestPath,
) {
  return report.issues.any((issue) {
    return issue.code == ARModelAssetCacheIntegrityIssueCode.orphanManifest &&
        issue.cacheKey == cacheKey &&
        issue.manifestPath == manifestPath;
  });
}

bool _isRepairableEntryIntegrityIssue(
  ARModelAssetCacheIntegrityIssueCode code,
) {
  return switch (code) {
    ARModelAssetCacheIntegrityIssueCode.missingManifest ||
    ARModelAssetCacheIntegrityIssueCode.manifestMissingFile ||
    ARModelAssetCacheIntegrityIssueCode.byteLengthMismatch ||
    ARModelAssetCacheIntegrityIssueCode.contentFingerprintMismatch ||
    ARModelAssetCacheIntegrityIssueCode.unsupportedFormat =>
      true,
    ARModelAssetCacheIntegrityIssueCode.orphanManifest => false,
  };
}

Map<String, Object?> _validationMetadata(
  ARModelAssetValidationReport validationReport,
) {
  return <String, Object?>{
    'target': validationReport.target.name,
    'isValid': validationReport.isValid,
    'hasWarnings': validationReport.hasWarnings,
    'summaryLabel': validationReport.summaryLabel,
    'issueLabels': validationReport.issueLabels,
    'errorLabels': validationReport.errorLabels,
    'warningLabels': validationReport.warningLabels,
    'usesAndroidPrimitiveFallback':
        validationReport.usesAndroidPrimitiveFallback,
  };
}

String cacheKeyFor(ARModelAsset asset) {
  final sourceIdentity = <String, Object?>{
    'path': asset.path,
    'source': asset.source.name,
    'format': asset.format.name,
    'package': asset.package,
  };
  return 'model_${_fingerprintString(_canonicalize(sourceIdentity))}';
}

String _cacheLockPathFor(String cacheDirectoryPath) =>
    '$cacheDirectoryPath.lock';

bool _isManifestPath(String path) => path.endsWith('.manifest.json');

bool _isTemporaryCachePath(String path) {
  final filename = path.split(Platform.pathSeparator).last;
  return filename.contains('.tmp.');
}

String _cacheKeyFromCachePath(String path) {
  final filename = path.split(Platform.pathSeparator).last;
  final dotIndex = filename.lastIndexOf('.');
  if (dotIndex <= 0) {
    return filename;
  }
  return filename.substring(0, dotIndex);
}

String _cacheKeyFromManifestPath(String path) {
  final filename = path.split(Platform.pathSeparator).last;
  const suffix = '.manifest.json';
  if (filename.endsWith(suffix)) {
    return filename.substring(0, filename.length - suffix.length);
  }
  return _cacheKeyFromCachePath(path);
}

String fingerprintBytes(List<int> bytes) => _fingerprintCodes(bytes);

bool _requiresCache(ARModelAsset asset) {
  return asset.source == ARModelAssetSource.file ||
      asset.source == ARModelAssetSource.network;
}

String _localFilePath(String path) {
  final uri = Uri.tryParse(path);
  if (uri != null && uri.scheme == 'file') {
    return uri.toFilePath();
  }
  return path;
}

String _extensionFor(ARModelAsset asset) {
  final preferred = switch (asset.format) {
    ARModelFormat.glb => 'glb',
    ARModelFormat.gltf => 'gltf',
    ARModelFormat.obj => 'obj',
    ARModelFormat.usdz => 'usdz',
    ARModelFormat.scn => 'scn',
    ARModelFormat.reality => 'reality',
    ARModelFormat.custom => _pathExtension(asset.path),
  };
  final sanitized = preferred.replaceAll(RegExp(r'[^a-z0-9]+'), '');
  return sanitized.isEmpty ? 'model' : sanitized;
}

String _pathExtension(String path) {
  final cleanPath = path.split('?').first.split('#').first;
  final segments = cleanPath.split('/');
  final filename = segments.isEmpty ? cleanPath : segments.last;
  final dotIndex = filename.lastIndexOf('.');
  if (dotIndex < 0 || dotIndex == filename.length - 1) {
    return 'model';
  }
  return filename.substring(dotIndex + 1).toLowerCase();
}

String _string(Object? value) {
  if (value is String && value.trim().isNotEmpty) {
    return value.trim();
  }
  throw FormatException('Expected non-empty string, got $value.');
}

String? _nullableString(Object? value) {
  if (value is String && value.trim().isNotEmpty) {
    return value.trim();
  }
  return null;
}

int? _nullableInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return null;
}

DateTime _dateTime(Object? value) {
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.parse(value).toUtc();
  }
  throw FormatException('Expected ISO-8601 date time, got $value.');
}

DateTime? _nullableDateTime(Object? value) {
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value)?.toUtc();
  }
  return null;
}

DateTime? _parseHttpDate(String? value) {
  if (value == null || value.trim().isEmpty) {
    return null;
  }
  try {
    return HttpDate.parse(value).toUtc();
  } on Object {
    return null;
  }
}

ARModelAssetNetworkMetadata _networkMetadataForResponse(
  HttpClientResponse response,
  Uri requestUri, {
  required bool includeContentLength,
}) {
  return ARModelAssetNetworkMetadata(
    responseUri: response.redirects.isEmpty
        ? requestUri.toString()
        : response.redirects.last.location.toString(),
    contentType: response.headers.contentType?.toString(),
    eTag: response.headers.value('etag'),
    lastModified: _parseHttpDate(response.headers.value('last-modified')),
    contentLength: includeContentLength && response.contentLength >= 0
        ? response.contentLength
        : null,
  );
}

Map<String, Object?> _objectMap(Object? value) {
  if (value is! Map) {
    return const <String, Object?>{};
  }
  return Map<String, Object?>.unmodifiable(
    value.map((key, value) => MapEntry(key.toString(), value)),
  );
}

ARModelAssetNetworkMetadata? _networkMetadata(Object? value) {
  if (value is! Map) {
    return null;
  }
  final metadata = ARModelAssetNetworkMetadata.fromMap(value);
  return metadata.isEmpty ? null : metadata;
}

String? _fingerprintExistingFile(File file) {
  if (!file.existsSync()) {
    return null;
  }
  return fingerprintBytes(file.readAsBytesSync());
}

_SourceSnapshot? _sourceSnapshotFromManifest(
  ARModelAssetCacheEntryManifest? manifest,
) {
  final byteLength = manifest?.sourceByteLength;
  final modifiedAt = manifest?.sourceModifiedAt;
  if (byteLength == null || modifiedAt == null) {
    return null;
  }
  return _SourceSnapshot(
    byteLength: byteLength,
    modifiedAt: modifiedAt,
    contentFingerprint: manifest?.sourceContentFingerprint,
  );
}

bool _sameDateTime(DateTime first, DateTime second) {
  return first.toUtc().microsecondsSinceEpoch ==
      second.toUtc().microsecondsSinceEpoch;
}

String _fingerprintString(String value) =>
    _fingerprintCodes(utf8.encode(value));

final BigInt _fnv64OffsetBasis = BigInt.parse(
  'cbf29ce484222325',
  radix: 16,
);
final BigInt _fnv64Prime = BigInt.parse('100000001b3', radix: 16);
final BigInt _fnv64Mask = BigInt.parse('ffffffffffffffff', radix: 16);

String _fingerprintCodes(Iterable<int> codes) {
  var hash = _fnv64OffsetBasis;
  for (final code in codes) {
    hash = hash ^ BigInt.from(code & 0xff);
    hash = (hash * _fnv64Prime) & _fnv64Mask;
  }
  return hash.toRadixString(16).padLeft(16, '0');
}

String _canonicalize(Object? value) {
  if (value is Map) {
    final entries = [
      for (final entry in value.entries)
        MapEntry(entry.key.toString(), entry.value),
    ]..sort((a, b) => a.key.compareTo(b.key));
    return '{${[
      for (final entry in entries)
        '${jsonEncode(entry.key)}:${_canonicalize(entry.value)}',
    ].join(',')}}';
  }
  if (value is Iterable) {
    return '[${[for (final item in value) _canonicalize(item)].join(',')}]';
  }
  if (value is DateTime) {
    return jsonEncode(value.toUtc().toIso8601String());
  }
  return jsonEncode(value);
}
