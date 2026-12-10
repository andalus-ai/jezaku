part of '../ar_model_asset_cache.dart';

enum ARModelAssetCacheStatus {
  passthrough,
  cached,
  cacheHit,
  missingSource,
  failed;

  String get label {
    return switch (this) {
      ARModelAssetCacheStatus.passthrough => 'Model cache not required',
      ARModelAssetCacheStatus.cached => 'Model cached',
      ARModelAssetCacheStatus.cacheHit => 'Model cache hit',
      ARModelAssetCacheStatus.missingSource => 'Model source missing',
      ARModelAssetCacheStatus.failed => 'Model cache failed',
    };
  }
}

class ARModelAssetCacheResult {
  const ARModelAssetCacheResult({
    required this.sourceAsset,
    required this.resolvedAsset,
    required this.validationReport,
    required this.status,
    required this.cacheKey,
    required this.resolvedAt,
    this.localPath,
    this.byteLength,
    this.contentFingerprint,
    this.errorMessage,
    this.manifest,
    this.networkMetadata,
    this.wasRevalidated = false,
    this.usedStaleCacheOnError = false,
  });

  final ARModelAsset sourceAsset;
  final ARModelAsset resolvedAsset;
  final ARModelAssetValidationReport validationReport;
  final ARModelAssetCacheStatus status;
  final String cacheKey;
  final DateTime resolvedAt;
  final String? localPath;
  final int? byteLength;
  final String? contentFingerprint;
  final String? errorMessage;
  final ARModelAssetCacheEntryManifest? manifest;
  final ARModelAssetNetworkMetadata? networkMetadata;
  final bool wasRevalidated;
  final bool usedStaleCacheOnError;

  bool get isResolved {
    return switch (status) {
      ARModelAssetCacheStatus.passthrough ||
      ARModelAssetCacheStatus.cached ||
      ARModelAssetCacheStatus.cacheHit =>
        true,
      ARModelAssetCacheStatus.missingSource ||
      ARModelAssetCacheStatus.failed =>
        false,
    };
  }

  bool get isCacheHit => status == ARModelAssetCacheStatus.cacheHit;

  bool get didWriteCache => status == ARModelAssetCacheStatus.cached;

  String get statusLabel => status.label;

  Map<String, Object?> toMetadata() {
    return <String, Object?>{
      'status': status.name,
      'statusLabel': statusLabel,
      'isResolved': isResolved,
      'cacheKey': cacheKey,
      'localPath': localPath,
      'byteLength': byteLength,
      'contentFingerprint': contentFingerprint,
      'networkMetadata': networkMetadata?.toMap(),
      'wasRevalidated': wasRevalidated,
      'usedStaleCacheOnError': usedStaleCacheOnError,
      'sourcePath': sourceAsset.path,
      'source': sourceAsset.source.name,
      'resolvedPath': resolvedAsset.path,
      'resolvedSource': resolvedAsset.source.name,
      'resolvedAt': resolvedAt.toUtc().toIso8601String(),
      'errorMessage': errorMessage,
      'manifest': manifest?.toMap(),
    };
  }
}

class ARModelAssetCacheStats {
  const ARModelAssetCacheStats({
    required this.entryCount,
    required this.byteLength,
  });

  final int entryCount;
  final int byteLength;

  bool get isEmpty => entryCount == 0;

  String get sizeLabel {
    if (byteLength < 1024) {
      return '$byteLength B';
    }
    if (byteLength < 1024 * 1024) {
      return '${(byteLength / 1024).toStringAsFixed(1)} KB';
    }
    return '${(byteLength / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class ARModelAssetCacheFreshnessPolicy {
  const ARModelAssetCacheFreshnessPolicy({
    this.networkMaxAge,
  });

  static const none = ARModelAssetCacheFreshnessPolicy();

  final Duration? networkMaxAge;

  bool get isNoop => networkMaxAge == null;
}

class ARModelAssetCacheEntry {
  const ARModelAssetCacheEntry({
    required this.cacheKey,
    required this.path,
    required this.manifestPath,
    required this.byteLength,
    required this.modifiedAt,
    this.manifest,
  });

  final String cacheKey;
  final String path;
  final String manifestPath;
  final int byteLength;
  final DateTime modifiedAt;
  final ARModelAssetCacheEntryManifest? manifest;

  bool get hasManifest => manifest != null;

  DateTime get lastUsedAt => manifest?.lastUsedAt ?? modifiedAt;

  DateTime? get createdAt => manifest?.createdAt;

  String? get sourcePath => manifest?.sourcePath;

  String? get source => manifest?.source;

  String? get format => manifest?.format;

  String? get contentFingerprint => manifest?.contentFingerprint;

  int? get sourceByteLength => manifest?.sourceByteLength;

  DateTime? get sourceModifiedAt => manifest?.sourceModifiedAt;

  String? get sourceContentFingerprint => manifest?.sourceContentFingerprint;

  ARModelAssetNetworkMetadata? get networkMetadata => manifest?.networkMetadata;

  Map<String, Object?> toMetadata() {
    return <String, Object?>{
      'cacheKey': cacheKey,
      'path': path,
      'manifestPath': manifestPath,
      'byteLength': byteLength,
      'modifiedAt': modifiedAt.toUtc().toIso8601String(),
      'lastUsedAt': lastUsedAt.toUtc().toIso8601String(),
      'hasManifest': hasManifest,
      'sourcePath': sourcePath,
      'source': source,
      'format': format,
      'contentFingerprint': contentFingerprint,
      'sourceByteLength': sourceByteLength,
      'sourceModifiedAt': sourceModifiedAt?.toUtc().toIso8601String(),
      'sourceContentFingerprint': sourceContentFingerprint,
      'networkMetadata': networkMetadata?.toMap(),
      'manifest': manifest?.toMap(),
    };
  }
}
