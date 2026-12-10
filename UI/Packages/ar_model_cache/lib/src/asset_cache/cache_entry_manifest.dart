part of '../ar_model_asset_cache.dart';

class ARModelAssetCacheEntryManifest {
  const ARModelAssetCacheEntryManifest({
    required this.cacheKey,
    required this.sourcePath,
    required this.source,
    required this.format,
    required this.resolvedPath,
    required this.resolvedSource,
    required this.createdAt,
    required this.lastUsedAt,
    this.package,
    this.byteLength,
    this.contentFingerprint,
    this.sourceByteLength,
    this.sourceModifiedAt,
    this.sourceContentFingerprint,
    this.networkMetadata,
    this.validation = const <String, Object?>{},
    this.renderProfile = const <String, Object?>{},
  });

  factory ARModelAssetCacheEntryManifest.fromMap(Map<dynamic, dynamic> map) {
    return ARModelAssetCacheEntryManifest(
      cacheKey: _string(map['cacheKey']),
      sourcePath: _string(map['sourcePath']),
      source: _string(map['source']),
      format: _string(map['format']),
      package: _nullableString(map['package']),
      resolvedPath: _string(map['resolvedPath']),
      resolvedSource: _string(map['resolvedSource']),
      byteLength: _nullableInt(map['byteLength']),
      contentFingerprint: _nullableString(map['contentFingerprint']),
      sourceByteLength: _nullableInt(map['sourceByteLength']),
      sourceModifiedAt: _nullableDateTime(map['sourceModifiedAt']),
      sourceContentFingerprint: _nullableString(
        map['sourceContentFingerprint'],
      ),
      networkMetadata: _networkMetadata(map['networkMetadata']),
      createdAt: _dateTime(map['createdAt']),
      lastUsedAt: _dateTime(map['lastUsedAt']),
      validation: _objectMap(map['validation']),
      renderProfile: _objectMap(map['renderProfile']),
    );
  }

  final String cacheKey;
  final String sourcePath;
  final String source;
  final String format;
  final String? package;
  final String resolvedPath;
  final String resolvedSource;
  final int? byteLength;
  final String? contentFingerprint;
  final int? sourceByteLength;
  final DateTime? sourceModifiedAt;
  final String? sourceContentFingerprint;
  final ARModelAssetNetworkMetadata? networkMetadata;
  final DateTime createdAt;
  final DateTime lastUsedAt;
  final Map<String, Object?> validation;
  final Map<String, Object?> renderProfile;

  Map<String, Object?> toMap() => <String, Object?>{
        'schemaVersion': 1,
        'cacheKey': cacheKey,
        'sourcePath': sourcePath,
        'source': source,
        'format': format,
        'package': package,
        'resolvedPath': resolvedPath,
        'resolvedSource': resolvedSource,
        'byteLength': byteLength,
        'contentFingerprint': contentFingerprint,
        'sourceByteLength': sourceByteLength,
        'sourceModifiedAt': sourceModifiedAt?.toUtc().toIso8601String(),
        'sourceContentFingerprint': sourceContentFingerprint,
        'networkMetadata': networkMetadata?.toMap(),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'lastUsedAt': lastUsedAt.toUtc().toIso8601String(),
        'validation': validation,
        'renderProfile': renderProfile,
      };

  ARModelAssetCacheEntryManifest copyWith({
    DateTime? lastUsedAt,
    int? byteLength,
    String? contentFingerprint,
    int? sourceByteLength,
    DateTime? sourceModifiedAt,
    String? sourceContentFingerprint,
    ARModelAssetNetworkMetadata? networkMetadata,
    Map<String, Object?>? validation,
    Map<String, Object?>? renderProfile,
    String? resolvedPath,
    String? resolvedSource,
  }) {
    return ARModelAssetCacheEntryManifest(
      cacheKey: cacheKey,
      sourcePath: sourcePath,
      source: source,
      format: format,
      package: package,
      resolvedPath: resolvedPath ?? this.resolvedPath,
      resolvedSource: resolvedSource ?? this.resolvedSource,
      byteLength: byteLength ?? this.byteLength,
      contentFingerprint: contentFingerprint ?? this.contentFingerprint,
      sourceByteLength: sourceByteLength ?? this.sourceByteLength,
      sourceModifiedAt: sourceModifiedAt ?? this.sourceModifiedAt,
      sourceContentFingerprint:
          sourceContentFingerprint ?? this.sourceContentFingerprint,
      networkMetadata: networkMetadata ?? this.networkMetadata,
      createdAt: createdAt,
      lastUsedAt: lastUsedAt ?? this.lastUsedAt,
      validation: validation ?? this.validation,
      renderProfile: renderProfile ?? this.renderProfile,
    );
  }
}
