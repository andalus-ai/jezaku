part of '../ar_model_asset_cache.dart';

class ARModelAssetCache {
  ARModelAssetCache({
    required Directory cacheDirectory,
    ARModelAssetByteFetcher fetcher = const HttpARModelAssetByteFetcher(),
    DateTime Function()? now,
  })  : _cacheDirectory = cacheDirectory,
        _fetcher = fetcher,
        _now = now ?? DateTime.now;

  final Directory _cacheDirectory;
  final ARModelAssetByteFetcher _fetcher;
  final DateTime Function() _now;
  final _CacheOperationQueue _operations = _CacheOperationQueue();

  Directory get cacheDirectory => _cacheDirectory;

  Future<ARModelAssetCacheResult> resolve(
    ARModelAsset asset, {
    bool refresh = false,
    ARModelAssetCacheFreshnessPolicy freshnessPolicy =
        ARModelAssetCacheFreshnessPolicy.none,
  }) async {
    _validateFreshnessPolicy(freshnessPolicy);
    if (!_requiresCache(asset)) {
      return _resolve(
        asset,
        refresh: refresh,
        freshnessPolicy: freshnessPolicy,
      );
    }
    return _operations.run(
      () => _withCacheLock(
        () => _resolve(
          asset,
          refresh: refresh,
          freshnessPolicy: freshnessPolicy,
        ),
      ),
    );
  }

  Future<ARModelAssetCacheResult> _resolve(
    ARModelAsset asset, {
    required bool refresh,
    required ARModelAssetCacheFreshnessPolicy freshnessPolicy,
  }) async {
    final resolvedAt = _now();
    final cacheKey = cacheKeyFor(asset);
    if (!_requiresCache(asset)) {
      return ARModelAssetCacheResult(
        sourceAsset: asset,
        resolvedAsset: asset,
        validationReport: asset.validate(),
        status: ARModelAssetCacheStatus.passthrough,
        cacheKey: cacheKey,
        resolvedAt: resolvedAt,
      );
    }

    await _cacheDirectory.create(recursive: true);
    final targetFile = File(_cachePathFor(asset, cacheKey));
    final hasCachedFile = await targetFile.exists();
    var shouldRefreshNetworkCacheHit = false;
    if (!refresh && hasCachedFile) {
      final shouldRefresh = switch (asset.source) {
        ARModelAssetSource.file => await _shouldRefreshLocalCacheHit(
            asset,
            targetFile,
            cacheKey,
          ),
        ARModelAssetSource.network => shouldRefreshNetworkCacheHit =
              await _shouldRefreshNetworkCacheHit(
            asset,
            cacheKey,
            freshnessPolicy: freshnessPolicy,
            checkedAt: resolvedAt,
          ),
        ARModelAssetSource.flutterAsset || ARModelAssetSource.bundle => false,
      };
      if (!shouldRefresh) {
        await _touchCacheEntry(targetFile, resolvedAt);
        return _cachedResult(
          sourceAsset: asset,
          localPath: targetFile.path,
          status: ARModelAssetCacheStatus.cacheHit,
          cacheKey: cacheKey,
          resolvedAt: resolvedAt,
        );
      }
    }

    try {
      final shouldRevalidateNetwork =
          (refresh || shouldRefreshNetworkCacheHit) &&
              hasCachedFile &&
              asset.source == ARModelAssetSource.network;
      final revalidationMetadata = shouldRevalidateNetwork
          ? (await _readManifest(cacheKey))?.networkMetadata
          : null;
      final readResult = switch (asset.source) {
        ARModelAssetSource.file => _ModelReadResult(
            bytes: await _readLocalFile(asset),
          ),
        ARModelAssetSource.network => await _readNetworkFile(
            asset,
            revalidationMetadata: revalidationMetadata,
          ),
        ARModelAssetSource.flutterAsset ||
        ARModelAssetSource.bundle =>
          const _ModelReadResult(bytes: <int>[]),
      };
      if (readResult.notModified) {
        if (!hasCachedFile) {
          throw StateError(
            'Model cache revalidation returned not modified without a '
            'cached file.',
          );
        }
        await _touchCacheEntry(targetFile, resolvedAt);
        return await _cachedResult(
          sourceAsset: asset,
          localPath: targetFile.path,
          status: ARModelAssetCacheStatus.cacheHit,
          cacheKey: cacheKey,
          resolvedAt: resolvedAt,
          networkMetadata: readResult.networkMetadata,
          wasRevalidated: true,
        );
      }
      final bytes = readResult.bytes;
      if (bytes == null) {
        return ARModelAssetCacheResult(
          sourceAsset: asset,
          resolvedAsset: asset,
          validationReport: asset.validate(),
          status: ARModelAssetCacheStatus.missingSource,
          cacheKey: cacheKey,
          resolvedAt: resolvedAt,
          errorMessage: 'Model source file does not exist.',
        );
      }

      await _writeBytesAtomically(targetFile, bytes);
      return await _cachedResult(
        sourceAsset: asset,
        localPath: targetFile.path,
        status: ARModelAssetCacheStatus.cached,
        cacheKey: cacheKey,
        resolvedAt: resolvedAt,
        byteLength: bytes.length,
        contentFingerprint: fingerprintBytes(bytes),
        networkMetadata: readResult.networkMetadata,
        preserveExistingNetworkMetadata: false,
        wasRevalidated: readResult.wasRevalidated,
      );
    } on Object catch (error) {
      final canUseStaleNetworkCache =
          asset.source == ARModelAssetSource.network &&
              hasCachedFile &&
              (refresh || shouldRefreshNetworkCacheHit);
      if (canUseStaleNetworkCache) {
        await _touchCacheEntry(targetFile, resolvedAt);
        return _cachedResult(
          sourceAsset: asset,
          localPath: targetFile.path,
          status: ARModelAssetCacheStatus.cacheHit,
          cacheKey: cacheKey,
          resolvedAt: resolvedAt,
          errorMessage: error.toString(),
          usedStaleCacheOnError: true,
        );
      }
      return ARModelAssetCacheResult(
        sourceAsset: asset,
        resolvedAsset: asset,
        validationReport: asset.validate(),
        status: ARModelAssetCacheStatus.failed,
        cacheKey: cacheKey,
        resolvedAt: resolvedAt,
        errorMessage: error.toString(),
      );
    }
  }

  Future<ARModelAssetCacheStats> inspect() async {
    final entries = await _cacheEntries();
    return _statsFor(entries);
  }

  Future<List<ARModelAssetCacheEntry>> inspectEntries() async {
    final entries = await _cacheEntries();
    entries.sort((a, b) => b.lastUsedAt.compareTo(a.lastUsedAt));
    return List<ARModelAssetCacheEntry>.unmodifiable(
      entries.map((entry) => entry.toPublicEntry()),
    );
  }

  Future<ARModelAssetCacheIntegrityReport> inspectIntegrity() async {
    final entries = await _cacheEntries();
    final stats = _statsFor(entries);
    final issues = <ARModelAssetCacheIntegrityIssue>[];

    for (final entry in entries) {
      final manifest = entry.manifest;
      if (manifest == null) {
        issues.add(
          ARModelAssetCacheIntegrityIssue(
            code: ARModelAssetCacheIntegrityIssueCode.missingManifest,
            cacheKey: entry.cacheKey,
            path: entry.path,
            manifestPath: entry.manifestPath,
            label: 'Cached model is missing its manifest.',
          ),
        );
        continue;
      }

      final manifestByteLength = manifest.byteLength;
      if (manifestByteLength != null &&
          manifestByteLength != entry.byteLength) {
        issues.add(
          ARModelAssetCacheIntegrityIssue(
            code: ARModelAssetCacheIntegrityIssueCode.byteLengthMismatch,
            cacheKey: entry.cacheKey,
            path: entry.path,
            manifestPath: entry.manifestPath,
            expected: manifestByteLength,
            actual: entry.byteLength,
            label: 'Cached model byte length differs from its manifest.',
          ),
        );
      }

      final manifestFingerprint = manifest.contentFingerprint;
      if (manifestFingerprint != null) {
        final actualFingerprint = _fingerprintExistingFile(entry.file);
        if (actualFingerprint != manifestFingerprint) {
          issues.add(
            ARModelAssetCacheIntegrityIssue(
              code: ARModelAssetCacheIntegrityIssueCode
                  .contentFingerprintMismatch,
              cacheKey: entry.cacheKey,
              path: entry.path,
              manifestPath: entry.manifestPath,
              expected: manifestFingerprint,
              actual: actualFingerprint,
              label: 'Cached model fingerprint differs from its manifest.',
            ),
          );
        }
      }

      if (!_isSupportedManifestFormat(manifest.format)) {
        issues.add(
          ARModelAssetCacheIntegrityIssue(
            code: ARModelAssetCacheIntegrityIssueCode.unsupportedFormat,
            cacheKey: entry.cacheKey,
            path: entry.path,
            manifestPath: entry.manifestPath,
            actual: manifest.format,
            label: 'Cached model manifest uses an unsupported format.',
          ),
        );
      }
    }

    final entryCacheKeys = {
      for (final entry in entries) entry.cacheKey,
    };
    for (final manifestFile in await _manifestFiles()) {
      final cacheKey = _cacheKeyFromManifestPath(manifestFile.path);
      final manifest = await _readManifestFile(manifestFile);
      if (!entryCacheKeys.contains(cacheKey)) {
        issues.add(
          ARModelAssetCacheIntegrityIssue(
            code: ARModelAssetCacheIntegrityIssueCode.orphanManifest,
            cacheKey: cacheKey,
            path: manifestFile.path,
            manifestPath: manifestFile.path,
            label: 'Model cache manifest has no matching cached file.',
          ),
        );
      }
      final resolvedPath = manifest?.resolvedPath;
      if (resolvedPath != null && !await File(resolvedPath).exists()) {
        issues.add(
          ARModelAssetCacheIntegrityIssue(
            code: ARModelAssetCacheIntegrityIssueCode.manifestMissingFile,
            cacheKey: cacheKey,
            path: resolvedPath,
            manifestPath: manifestFile.path,
            label: 'Model cache manifest points to a missing cached file.',
          ),
        );
      }
    }

    return ARModelAssetCacheIntegrityReport(
      stats: stats,
      issues: List<ARModelAssetCacheIntegrityIssue>.unmodifiable(issues),
    );
  }

  Future<ARModelAssetCacheRepairResult> repairManifests() async {
    return _operations.run(() => _withCacheLock(_repairManifests));
  }

  Future<ARModelAssetCacheRepairResult> _repairManifests() async {
    final entries = await _cacheEntries();
    final beforeStats = _statsFor(entries);
    final repairedManifestPaths = <String>[];
    final skippedPaths = <String>[];
    for (final entry in entries) {
      if (entry.manifest != null) {
        continue;
      }
      try {
        final manifest = _recoveredManifestFor(entry);
        await _writeManifest(manifest);
        repairedManifestPaths.add(entry.manifestPath);
      } on Object {
        skippedPaths.add(entry.path);
      }
    }
    return ARModelAssetCacheRepairResult(
      beforeStats: beforeStats,
      afterStats: _statsFor(await _cacheEntries()),
      repairedManifestPaths: List<String>.unmodifiable(repairedManifestPaths),
      skippedPaths: List<String>.unmodifiable(skippedPaths),
    );
  }

  Future<ARModelAssetCacheIntegrityRepairResult> repairIntegrity() async {
    return _operations.run(() => _withCacheLock(_repairIntegrity));
  }

  Future<ARModelAssetCacheIntegrityRepairResult> _repairIntegrity() async {
    final beforeReport = await inspectIntegrity();
    final entries = await _cacheEntries();
    final repairedManifestPaths = <String>[];
    final removedManifestPaths = <String>[];
    final skippedPaths = <String>[];

    for (final entry in entries) {
      if (!_hasRepairableEntryIntegrityIssue(beforeReport, entry.cacheKey)) {
        continue;
      }
      try {
        final manifest = _repairedManifestFor(entry);
        await _writeManifest(manifest);
        repairedManifestPaths.add(entry.manifestPath);
      } on Object {
        skippedPaths.add(entry.path);
      }
    }

    final entryCacheKeys = {
      for (final entry in entries) entry.cacheKey,
    };
    for (final manifestFile in await _manifestFiles()) {
      final manifestPath = manifestFile.path;
      final cacheKey = _cacheKeyFromManifestPath(manifestPath);
      if (entryCacheKeys.contains(cacheKey) ||
          !_hasOrphanManifestIssue(beforeReport, cacheKey, manifestPath)) {
        continue;
      }
      try {
        if (await _deleteManifestIfExists(manifestPath)) {
          removedManifestPaths.add(manifestPath);
        }
      } on Object {
        skippedPaths.add(manifestPath);
      }
    }

    return ARModelAssetCacheIntegrityRepairResult(
      beforeReport: beforeReport,
      afterReport: await inspectIntegrity(),
      repairedManifestPaths: List<String>.unmodifiable(repairedManifestPaths),
      removedManifestPaths: List<String>.unmodifiable(removedManifestPaths),
      skippedPaths: List<String>.unmodifiable(skippedPaths),
    );
  }

  Future<void> clear() async {
    return _operations.run(
      () => _withCacheLock(() async {
        if (await _cacheDirectory.exists()) {
          await _cacheDirectory.delete(recursive: true);
        }
      }),
    );
  }

  Future<ARModelAssetCacheTemporaryFileCleanupResult> cleanupTemporaryFiles({
    Duration minimumAge = Duration.zero,
  }) async {
    return _operations.run(
      () => _withCacheLock(
        () => _cleanupTemporaryFiles(minimumAge: minimumAge),
      ),
    );
  }

  Future<ARModelAssetCacheTemporaryFileCleanupResult> _cleanupTemporaryFiles({
    required Duration minimumAge,
  }) async {
    _validateTemporaryFileCleanupAge(minimumAge);
    final cutoff = _now().toUtc().subtract(minimumAge);
    final removedPaths = <String>[];
    final skippedPaths = <String>[];
    var removedByteLength = 0;

    for (final tempFile in await _temporaryCacheFiles()) {
      if (minimumAge > Duration.zero && tempFile.modifiedAt.isAfter(cutoff)) {
        continue;
      }
      try {
        if (await _deleteFileIfExists(tempFile.path)) {
          removedPaths.add(tempFile.path);
          removedByteLength += tempFile.byteLength;
        }
      } on Object {
        skippedPaths.add(tempFile.path);
      }
    }

    return ARModelAssetCacheTemporaryFileCleanupResult(
      removedPaths: List<String>.unmodifiable(removedPaths),
      skippedPaths: List<String>.unmodifiable(skippedPaths),
      removedByteLength: removedByteLength,
    );
  }

  Future<ARModelAssetCachePruneResult> prune({
    ARModelAssetCachePrunePolicy policy = const ARModelAssetCachePrunePolicy(),
  }) async {
    return _operations.run(
      () => _withCacheLock(() => _prune(policy: policy)),
    );
  }

  Future<ARModelAssetCachePruneResult> _prune({
    required ARModelAssetCachePrunePolicy policy,
  }) async {
    _validatePrunePolicy(policy);
    final entries = await _cacheEntries();
    final beforeStats = _statsFor(entries);
    if (entries.isEmpty || policy.isNoop) {
      return ARModelAssetCachePruneResult(
        beforeStats: beforeStats,
        afterStats: beforeStats,
      );
    }

    final retained = entries.toList()
      ..sort((a, b) => a.lastUsedAt.compareTo(b.lastUsedAt));
    final removalCandidates = <_CacheEntry>[];

    final maxAge = policy.maxAge;
    if (maxAge != null) {
      final cutoff = _now().toUtc().subtract(maxAge);
      removalCandidates.addAll(
        retained.where((entry) => entry.lastUsedAt.isBefore(cutoff)),
      );
      retained.removeWhere((entry) => removalCandidates.contains(entry));
    }

    final maxEntries = policy.maxEntries;
    if (maxEntries != null && retained.length > maxEntries) {
      final removeCount = retained.length - maxEntries;
      removalCandidates.addAll(retained.take(removeCount));
      retained.removeRange(0, removeCount);
    }

    final maxBytes = policy.maxBytes;
    if (maxBytes != null) {
      var retainedBytes = _byteLengthFor(retained);
      while (retained.isNotEmpty && retainedBytes > maxBytes) {
        final entry = retained.removeAt(0);
        removalCandidates.add(entry);
        retainedBytes -= entry.byteLength;
      }
    }

    final removedEntries = await _deleteEntries(removalCandidates);
    final removedPaths = {
      for (final entry in removedEntries) entry.path,
    };
    final afterEntries =
        entries.where((entry) => !removedPaths.contains(entry.path)).toList();
    return ARModelAssetCachePruneResult(
      beforeStats: beforeStats,
      afterStats: _statsFor(afterEntries),
      removedPaths: [
        for (final entry in removedEntries) entry.path,
      ],
      removedByteLength: _byteLengthFor(removedEntries),
    );
  }

  Future<List<int>?> _readLocalFile(ARModelAsset asset) async {
    final file = File(_localFilePath(asset.path));
    if (!await file.exists()) {
      return null;
    }
    return file.readAsBytes();
  }

  Future<bool> _shouldRefreshLocalCacheHit(
    ARModelAsset asset,
    File cachedFile,
    String cacheKey,
  ) async {
    if (asset.source != ARModelAssetSource.file) {
      return false;
    }
    try {
      final sourceFile = File(_localFilePath(asset.path));
      if (!await sourceFile.exists()) {
        return false;
      }
      final sourceStat = await sourceFile.stat();
      final manifest = await _readManifest(cacheKey);
      final manifestSourceByteLength = manifest?.sourceByteLength;
      final manifestSourceModifiedAt = manifest?.sourceModifiedAt;
      if (manifestSourceByteLength != null &&
          manifestSourceModifiedAt != null) {
        if (sourceStat.size != manifestSourceByteLength) {
          return true;
        }
        if (_sameDateTime(
          sourceStat.modified.toUtc(),
          manifestSourceModifiedAt,
        )) {
          return false;
        }
        final sourceFingerprint = _fingerprintExistingFile(sourceFile);
        final manifestSourceFingerprint =
            manifest?.sourceContentFingerprint ?? manifest?.contentFingerprint;
        if (manifestSourceFingerprint != null) {
          return sourceFingerprint != manifestSourceFingerprint;
        }
      }
      final cachedStat = await cachedFile.stat();
      if (sourceStat.size != cachedStat.size) {
        return true;
      }
      final sourceFingerprint = _fingerprintExistingFile(sourceFile);
      final manifestFingerprint = manifest?.contentFingerprint;
      if (manifestFingerprint != null) {
        return sourceFingerprint != manifestFingerprint;
      }
      return sourceFingerprint != _fingerprintExistingFile(cachedFile);
    } on Object {
      return false;
    }
  }

  Future<bool> _shouldRefreshNetworkCacheHit(
    ARModelAsset asset,
    String cacheKey, {
    required ARModelAssetCacheFreshnessPolicy freshnessPolicy,
    required DateTime checkedAt,
  }) async {
    if (asset.source != ARModelAssetSource.network || freshnessPolicy.isNoop) {
      return false;
    }
    final maxAge = freshnessPolicy.networkMaxAge;
    if (maxAge == null) {
      return false;
    }
    try {
      final manifest = await _readManifest(cacheKey);
      final fetchedAt =
          manifest?.networkMetadata?.fetchedAt ?? manifest?.createdAt;
      if (fetchedAt == null) {
        return true;
      }
      if (fetchedAt.toUtc().isAfter(checkedAt.toUtc())) {
        return false;
      }
      final age = checkedAt.toUtc().difference(fetchedAt.toUtc());
      return !age.isNegative && age >= maxAge;
    } on Object {
      return false;
    }
  }

  Future<_SourceSnapshot?> _sourceSnapshotForLocalAsset(
    ARModelAsset asset, {
    String? contentFingerprint,
  }) async {
    if (asset.source != ARModelAssetSource.file) {
      return null;
    }
    final sourceFile = File(_localFilePath(asset.path));
    try {
      if (!await sourceFile.exists()) {
        return null;
      }
      final stat = await sourceFile.stat();
      return _SourceSnapshot(
        byteLength: stat.size,
        modifiedAt: stat.modified.toUtc(),
        contentFingerprint:
            contentFingerprint ?? _fingerprintExistingFile(sourceFile),
      );
    } on Object {
      return null;
    }
  }

  Future<void> _touchCacheEntry(File file, DateTime touchedAt) async {
    try {
      await file.setLastModified(touchedAt.toUtc());
    } on FileSystemException {
      // A cache hit remains usable even if the filesystem rejects recency touch.
    }
  }

  Future<_ModelReadResult> _readNetworkFile(
    ARModelAsset asset, {
    ARModelAssetNetworkMetadata? revalidationMetadata,
  }) async {
    final uri = Uri.tryParse(asset.path);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw ArgumentError.value(
        asset.path,
        'asset.path',
        'Network model asset paths must be http or https URLs.',
      );
    }
    final fetcher = _fetcher;
    final revalidationRequest = ARModelAssetRevalidationRequest.fromMetadata(
      revalidationMetadata,
    );
    if (fetcher is ARModelAssetConditionalFetcher &&
        revalidationRequest.hasValidators) {
      final result = await fetcher.revalidate(uri, revalidationRequest);
      if (result.notModified) {
        final updateMetadata = result.networkMetadata;
        return _ModelReadResult(
          bytes: null,
          networkMetadata:
              updateMetadata?.mergeWithFallback(revalidationMetadata) ??
                  revalidationMetadata,
          notModified: true,
          wasRevalidated: true,
        );
      }
      final bytes = result.bytes;
      if (bytes == null) {
        throw StateError('Model cache revalidation did not return bytes.');
      }
      return _ModelReadResult(
        bytes: bytes,
        networkMetadata: result.networkMetadata,
        wasRevalidated: true,
      );
    }
    if (fetcher is ARModelAssetResponseMetadataFetcher) {
      final fetchResult = await fetcher.fetchWithMetadata(uri);
      return _ModelReadResult(
        bytes: fetchResult.bytes,
        networkMetadata: fetchResult.networkMetadata,
      );
    }
    return _ModelReadResult(bytes: await fetcher.fetch(uri));
  }

  Future<T> _withCacheLock<T>(Future<T> Function() operation) async {
    final parent = _cacheDirectory.parent;
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }
    final lockPath = _cacheLockPathFor(_cacheDirectory.path);
    return _cacheDirectoryLocks.run(lockPath, () async {
      final lockFile = File(lockPath);
      final lock = await lockFile.open(mode: FileMode.append);
      try {
        await lock.lock();
        return await operation();
      } finally {
        try {
          await lock.unlock();
        } finally {
          await lock.close();
        }
      }
    });
  }

  Future<ARModelAssetCacheResult> _cachedResult({
    required ARModelAsset sourceAsset,
    required String localPath,
    required ARModelAssetCacheStatus status,
    required String cacheKey,
    required DateTime resolvedAt,
    int? byteLength,
    String? contentFingerprint,
    ARModelAssetNetworkMetadata? networkMetadata,
    bool preserveExistingNetworkMetadata = true,
    bool wasRevalidated = false,
    bool usedStaleCacheOnError = false,
    String? errorMessage,
  }) async {
    final file = File(localPath);
    final effectiveByteLength =
        byteLength ?? (file.existsSync() ? file.lengthSync() : null);
    final effectiveContentFingerprint =
        contentFingerprint ?? _fingerprintExistingFile(file);
    final existingManifest = await _readManifest(cacheKey);
    final baseNetworkMetadata = sourceAsset.source == ARModelAssetSource.network
        ? networkMetadata ??
            (preserveExistingNetworkMetadata
                ? existingManifest?.networkMetadata
                : null)
        : null;
    final shouldStampNetworkFetch =
        sourceAsset.source == ARModelAssetSource.network &&
            (status == ARModelAssetCacheStatus.cached || wasRevalidated);
    final effectiveNetworkMetadata = shouldStampNetworkFetch
        ? (baseNetworkMetadata ?? const ARModelAssetNetworkMetadata())
            .copyWith(fetchedAt: resolvedAt.toUtc())
        : baseNetworkMetadata;
    final sourceSnapshot = status == ARModelAssetCacheStatus.cached
        ? await _sourceSnapshotForLocalAsset(
            sourceAsset,
            contentFingerprint: effectiveContentFingerprint,
          )
        : _sourceSnapshotFromManifest(existingManifest);
    final resolvedAsset = _cachedAsset(
      sourceAsset: sourceAsset,
      localPath: localPath,
      cacheKey: cacheKey,
      resolvedAt: resolvedAt,
      contentFingerprint: effectiveContentFingerprint,
      networkMetadata: effectiveNetworkMetadata,
    );
    final validationReport = resolvedAsset.validate();
    final manifest = _manifestFor(
      sourceAsset: sourceAsset,
      resolvedAsset: resolvedAsset,
      validationReport: validationReport,
      existingManifest: existingManifest,
      cacheKey: cacheKey,
      resolvedAt: resolvedAt,
      byteLength: effectiveByteLength,
      contentFingerprint: effectiveContentFingerprint,
      sourceSnapshot: sourceSnapshot,
      networkMetadata: effectiveNetworkMetadata,
    );
    await _writeManifest(manifest);
    return ARModelAssetCacheResult(
      sourceAsset: sourceAsset,
      resolvedAsset: resolvedAsset,
      validationReport: validationReport,
      status: status,
      cacheKey: cacheKey,
      resolvedAt: resolvedAt,
      localPath: localPath,
      byteLength: effectiveByteLength,
      contentFingerprint: effectiveContentFingerprint,
      manifest: manifest,
      networkMetadata: effectiveNetworkMetadata,
      wasRevalidated: wasRevalidated,
      usedStaleCacheOnError: usedStaleCacheOnError,
      errorMessage: errorMessage,
    );
  }

  ARModelAsset _cachedAsset({
    required ARModelAsset sourceAsset,
    required String localPath,
    required String cacheKey,
    required DateTime resolvedAt,
    String? contentFingerprint,
    ARModelAssetNetworkMetadata? networkMetadata,
  }) {
    return ARModelAsset.fromPath(
      localPath,
      format: sourceAsset.format,
      source: ARModelAssetSource.file,
      fallbackSizeMeters: sourceAsset.fallbackSizeMeters,
      centerOrigin: sourceAsset.centerOrigin,
      metadata: <String, Object?>{
        ...sourceAsset.metadata,
        'modelCacheKey': cacheKey,
        'modelCacheSourcePath': sourceAsset.path,
        'modelCacheSource': sourceAsset.source.name,
        'modelCacheResolvedAt': resolvedAt.toUtc().toIso8601String(),
        if (contentFingerprint != null)
          'modelCacheContentFingerprint': contentFingerprint,
        if (networkMetadata != null)
          'modelCacheNetworkMetadata': networkMetadata.toMap(),
      },
    );
  }

  String _cachePathFor(ARModelAsset asset, String cacheKey) {
    return '${_cacheDirectory.path}/$cacheKey.${_extensionFor(asset)}';
  }

  String _manifestPathFor(String cacheKey) {
    return '${_cacheDirectory.path}/$cacheKey.manifest.json';
  }

  Future<List<_CacheEntry>> _cacheEntries() async {
    if (!await _cacheDirectory.exists()) {
      return const <_CacheEntry>[];
    }
    final entries = <_CacheEntry>[];
    try {
      await for (final entity in _cacheDirectory.list()) {
        if (entity is! File) {
          continue;
        }
        if (_isManifestPath(entity.path) ||
            _isTemporaryCachePath(entity.path)) {
          continue;
        }
        final stat = await entity.stat();
        final cacheKey = _cacheKeyFromCachePath(entity.path);
        entries.add(
          _CacheEntry(
            file: entity,
            cacheKey: cacheKey,
            path: entity.path,
            manifestPath: _manifestPathFor(cacheKey),
            manifest: await _readManifest(cacheKey),
            byteLength: stat.size,
            modifiedAt: stat.modified.toUtc(),
          ),
        );
      }
    } on PathNotFoundException {
      return const <_CacheEntry>[];
    }
    return entries;
  }

  Future<ARModelAssetCacheEntryManifest?> _readManifest(
    String cacheKey,
  ) async {
    return _readManifestFile(File(_manifestPathFor(cacheKey)));
  }

  Future<ARModelAssetCacheEntryManifest?> _readManifestFile(
    File file,
  ) async {
    try {
      if (!await file.exists()) {
        return null;
      }
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map) {
        return ARModelAssetCacheEntryManifest.fromMap(decoded);
      }
    } on Object {
      return null;
    }
    return null;
  }

  Future<List<File>> _manifestFiles() async {
    if (!await _cacheDirectory.exists()) {
      return const <File>[];
    }
    final files = <File>[];
    try {
      await for (final entity in _cacheDirectory.list()) {
        if (entity is File && _isManifestPath(entity.path)) {
          files.add(entity);
        }
      }
    } on PathNotFoundException {
      return const <File>[];
    }
    files.sort((a, b) => a.path.compareTo(b.path));
    return files;
  }

  Future<List<_TemporaryCacheFile>> _temporaryCacheFiles() async {
    if (!await _cacheDirectory.exists()) {
      return const <_TemporaryCacheFile>[];
    }
    final files = <_TemporaryCacheFile>[];
    try {
      await for (final entity in _cacheDirectory.list()) {
        if (entity is File && _isTemporaryCachePath(entity.path)) {
          final stat = await entity.stat();
          files.add(
            _TemporaryCacheFile(
              path: entity.path,
              byteLength: stat.size,
              modifiedAt: stat.modified.toUtc(),
            ),
          );
        }
      }
    } on PathNotFoundException {
      return const <_TemporaryCacheFile>[];
    }
    files.sort((a, b) => a.path.compareTo(b.path));
    return files;
  }

  Future<void> _writeManifest(
    ARModelAssetCacheEntryManifest manifest,
  ) async {
    final file = File(_manifestPathFor(manifest.cacheKey));
    await _writeStringAtomically(file, jsonEncode(manifest.toMap()));
  }

  ARModelAssetCacheEntryManifest _manifestFor({
    required ARModelAsset sourceAsset,
    required ARModelAsset resolvedAsset,
    required ARModelAssetValidationReport validationReport,
    required ARModelAssetCacheEntryManifest? existingManifest,
    required String cacheKey,
    required DateTime resolvedAt,
    required int? byteLength,
    required String? contentFingerprint,
    required _SourceSnapshot? sourceSnapshot,
    required ARModelAssetNetworkMetadata? networkMetadata,
  }) {
    final renderProfile = resolvedAsset.renderProfile();
    return ARModelAssetCacheEntryManifest(
      cacheKey: cacheKey,
      sourcePath: sourceAsset.path,
      source: sourceAsset.source.name,
      format: sourceAsset.format.name,
      package: sourceAsset.package,
      resolvedPath: resolvedAsset.path,
      resolvedSource: resolvedAsset.source.name,
      byteLength: byteLength,
      contentFingerprint: contentFingerprint,
      sourceByteLength: sourceSnapshot?.byteLength,
      sourceModifiedAt: sourceSnapshot?.modifiedAt,
      sourceContentFingerprint: sourceSnapshot?.contentFingerprint,
      networkMetadata: sourceAsset.source == ARModelAssetSource.network
          ? networkMetadata
          : null,
      createdAt: existingManifest?.createdAt ?? resolvedAt.toUtc(),
      lastUsedAt: resolvedAt.toUtc(),
      validation: <String, Object?>{
        ..._validationMetadata(validationReport),
      },
      renderProfile: renderProfile.toMap(),
    );
  }

  ARModelAssetCacheEntryManifest _recoveredManifestFor(_CacheEntry entry) {
    final recoveredAt = _now().toUtc();
    final asset = ARModelAsset.fromPath(
      entry.path,
      source: ARModelAssetSource.file,
      metadata: <String, Object?>{
        'modelCacheRecoveredManifest': true,
        'modelCacheRecoveredAt': recoveredAt.toIso8601String(),
      },
    );
    final validationReport = asset.validate();
    return ARModelAssetCacheEntryManifest(
      cacheKey: entry.cacheKey,
      sourcePath: entry.path,
      source: ARModelAssetSource.file.name,
      format: asset.format.name,
      resolvedPath: entry.path,
      resolvedSource: ARModelAssetSource.file.name,
      byteLength: entry.byteLength,
      contentFingerprint: _fingerprintExistingFile(entry.file),
      sourceByteLength: entry.byteLength,
      sourceModifiedAt: entry.modifiedAt,
      sourceContentFingerprint: _fingerprintExistingFile(entry.file),
      createdAt: entry.modifiedAt,
      lastUsedAt: entry.modifiedAt,
      validation: <String, Object?>{
        ..._validationMetadata(validationReport),
        'recoveredManifest': true,
        'recoveredAt': recoveredAt.toIso8601String(),
      },
      renderProfile: asset.renderProfile().toMap(),
    );
  }

  ARModelAssetCacheEntryManifest _repairedManifestFor(_CacheEntry entry) {
    final existing = entry.manifest;
    if (existing == null) {
      return _recoveredManifestFor(entry);
    }
    final repairedAt = _now().toUtc();
    final asset = ARModelAsset.fromPath(
      entry.path,
      source: ARModelAssetSource.file,
      metadata: <String, Object?>{
        'modelCacheRepairedManifest': true,
        'modelCacheRepairedAt': repairedAt.toIso8601String(),
      },
    );
    if (asset.format == ARModelFormat.custom &&
        !_isSupportedManifestFormat(existing.format)) {
      throw StateError(
        'Cannot infer a supported model format from ${entry.path}.',
      );
    }
    final validationReport = asset.validate();
    return ARModelAssetCacheEntryManifest(
      cacheKey: entry.cacheKey,
      sourcePath: existing.sourcePath,
      source: existing.source,
      format: asset.format == ARModelFormat.custom
          ? existing.format
          : asset.format.name,
      package: existing.package,
      resolvedPath: entry.path,
      resolvedSource: ARModelAssetSource.file.name,
      byteLength: entry.byteLength,
      contentFingerprint: _fingerprintExistingFile(entry.file),
      sourceByteLength: existing.sourceByteLength,
      sourceModifiedAt: existing.sourceModifiedAt,
      sourceContentFingerprint: existing.sourceContentFingerprint,
      networkMetadata: existing.networkMetadata,
      createdAt: existing.createdAt,
      lastUsedAt: existing.lastUsedAt,
      validation: <String, Object?>{
        ..._validationMetadata(validationReport),
        'repairedIntegrity': true,
        'repairedAt': repairedAt.toIso8601String(),
      },
      renderProfile: asset.renderProfile().toMap(),
    );
  }
}
