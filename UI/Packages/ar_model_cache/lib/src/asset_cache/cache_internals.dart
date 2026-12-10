part of '../ar_model_asset_cache.dart';

class _CacheOperationQueue {
  Future<void> _tail = Future<void>.value();

  Future<T> run<T>(Future<T> Function() operation) {
    final next = _tail.then((_) => operation());
    _tail = next.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return next;
  }
}

final _cacheDirectoryLocks = _CacheDirectoryLockRegistry();

class _CacheDirectoryLockRegistry {
  final _tails = <String, Future<void>>{};

  Future<T> run<T>(String key, Future<T> Function() operation) {
    final tail = _tails[key] ?? Future<void>.value();
    final next = tail.then((_) => operation());
    final nextTail = next.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    _tails[key] = nextTail;
    nextTail.whenComplete(() {
      if (identical(_tails[key], nextTail)) {
        _tails.remove(key);
      }
    });
    return next;
  }
}

class _TemporaryCacheFile {
  const _TemporaryCacheFile({
    required this.path,
    required this.byteLength,
    required this.modifiedAt,
  });

  final String path;
  final int byteLength;
  final DateTime modifiedAt;
}

class _SourceSnapshot {
  const _SourceSnapshot({
    required this.byteLength,
    required this.modifiedAt,
    required this.contentFingerprint,
  });

  final int byteLength;
  final DateTime modifiedAt;
  final String? contentFingerprint;
}

class _ModelReadResult {
  const _ModelReadResult({
    required this.bytes,
    this.networkMetadata,
    this.notModified = false,
    this.wasRevalidated = false,
  });

  final List<int>? bytes;
  final ARModelAssetNetworkMetadata? networkMetadata;
  final bool notModified;
  final bool wasRevalidated;
}

class _CacheEntry {
  const _CacheEntry({
    required this.file,
    required this.cacheKey,
    required this.path,
    required this.manifestPath,
    required this.manifest,
    required this.byteLength,
    required this.modifiedAt,
  });

  final File file;
  final String cacheKey;
  final String path;
  final String manifestPath;
  final ARModelAssetCacheEntryManifest? manifest;
  final int byteLength;
  final DateTime modifiedAt;

  DateTime get lastUsedAt => manifest?.lastUsedAt ?? modifiedAt;

  ARModelAssetCacheEntry toPublicEntry() {
    return ARModelAssetCacheEntry(
      cacheKey: cacheKey,
      path: path,
      manifestPath: manifestPath,
      byteLength: byteLength,
      modifiedAt: modifiedAt,
      manifest: manifest,
    );
  }
}
