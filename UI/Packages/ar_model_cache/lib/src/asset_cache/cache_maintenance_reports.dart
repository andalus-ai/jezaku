part of '../ar_model_asset_cache.dart';

class ARModelAssetCachePrunePolicy {
  const ARModelAssetCachePrunePolicy({
    this.maxEntries,
    this.maxBytes,
    this.maxAge,
  })  : assert(maxEntries == null || maxEntries >= 0),
        assert(maxBytes == null || maxBytes >= 0);

  final int? maxEntries;
  final int? maxBytes;
  final Duration? maxAge;

  bool get isNoop => maxEntries == null && maxBytes == null && maxAge == null;
}

class ARModelAssetCachePruneResult {
  const ARModelAssetCachePruneResult({
    required this.beforeStats,
    required this.afterStats,
    this.removedPaths = const <String>[],
    this.removedByteLength = 0,
  });

  final ARModelAssetCacheStats beforeStats;
  final ARModelAssetCacheStats afterStats;
  final List<String> removedPaths;
  final int removedByteLength;

  int get removedEntryCount => removedPaths.length;

  bool get didPrune => removedEntryCount > 0;

  String get summaryLabel {
    if (!didPrune) {
      return 'Model cache already within retention policy';
    }
    final entryLabel = removedEntryCount == 1 ? 'entry' : 'entries';
    return 'Pruned $removedEntryCount model cache $entryLabel';
  }

  Map<String, Object?> toMetadata() {
    return <String, Object?>{
      'removedEntryCount': removedEntryCount,
      'removedByteLength': removedByteLength,
      'removedPaths': removedPaths,
      'beforeEntryCount': beforeStats.entryCount,
      'beforeByteLength': beforeStats.byteLength,
      'afterEntryCount': afterStats.entryCount,
      'afterByteLength': afterStats.byteLength,
      'summaryLabel': summaryLabel,
    };
  }
}

class ARModelAssetCacheTemporaryFileCleanupResult {
  const ARModelAssetCacheTemporaryFileCleanupResult({
    this.removedPaths = const <String>[],
    this.skippedPaths = const <String>[],
    this.removedByteLength = 0,
  });

  final List<String> removedPaths;
  final List<String> skippedPaths;
  final int removedByteLength;

  int get removedFileCount => removedPaths.length;

  int get skippedFileCount => skippedPaths.length;

  bool get didCleanup => removedFileCount > 0;

  String get summaryLabel {
    if (!didCleanup && skippedFileCount == 0) {
      return 'Model cache temporary files already clean';
    }
    final fileLabel = removedFileCount == 1 ? 'file' : 'files';
    if (skippedFileCount == 0) {
      return 'Removed $removedFileCount model cache temporary $fileLabel';
    }
    return 'Removed $removedFileCount model cache temporary $fileLabel, '
        'skipped $skippedFileCount';
  }

  Map<String, Object?> toMetadata() {
    return <String, Object?>{
      'removedFileCount': removedFileCount,
      'skippedFileCount': skippedFileCount,
      'removedByteLength': removedByteLength,
      'removedPaths': removedPaths,
      'skippedPaths': skippedPaths,
      'summaryLabel': summaryLabel,
    };
  }
}

class ARModelAssetCacheRepairResult {
  const ARModelAssetCacheRepairResult({
    required this.beforeStats,
    required this.afterStats,
    this.repairedManifestPaths = const <String>[],
    this.skippedPaths = const <String>[],
  });

  final ARModelAssetCacheStats beforeStats;
  final ARModelAssetCacheStats afterStats;
  final List<String> repairedManifestPaths;
  final List<String> skippedPaths;

  int get repairedEntryCount => repairedManifestPaths.length;

  int get skippedEntryCount => skippedPaths.length;

  bool get didRepair => repairedEntryCount > 0;

  String get summaryLabel {
    if (!didRepair && skippedEntryCount == 0) {
      return 'Model cache manifests already healthy';
    }
    final repairedLabel = repairedEntryCount == 1 ? 'manifest' : 'manifests';
    if (skippedEntryCount == 0) {
      return 'Repaired $repairedEntryCount model cache $repairedLabel';
    }
    return 'Repaired $repairedEntryCount model cache $repairedLabel, '
        'skipped $skippedEntryCount';
  }

  Map<String, Object?> toMetadata() {
    return <String, Object?>{
      'repairedEntryCount': repairedEntryCount,
      'skippedEntryCount': skippedEntryCount,
      'repairedManifestPaths': repairedManifestPaths,
      'skippedPaths': skippedPaths,
      'beforeEntryCount': beforeStats.entryCount,
      'beforeByteLength': beforeStats.byteLength,
      'afterEntryCount': afterStats.entryCount,
      'afterByteLength': afterStats.byteLength,
      'summaryLabel': summaryLabel,
    };
  }
}

class ARModelAssetCacheIntegrityRepairResult {
  const ARModelAssetCacheIntegrityRepairResult({
    required this.beforeReport,
    required this.afterReport,
    this.repairedManifestPaths = const <String>[],
    this.removedManifestPaths = const <String>[],
    this.skippedPaths = const <String>[],
  });

  final ARModelAssetCacheIntegrityReport beforeReport;
  final ARModelAssetCacheIntegrityReport afterReport;
  final List<String> repairedManifestPaths;
  final List<String> removedManifestPaths;
  final List<String> skippedPaths;

  int get repairedManifestCount => repairedManifestPaths.length;

  int get removedManifestCount => removedManifestPaths.length;

  int get skippedCount => skippedPaths.length;

  bool get didRepair => repairedManifestCount > 0 || removedManifestCount > 0;

  bool get isFullyRepaired => afterReport.isHealthy;

  String get summaryLabel {
    if (!didRepair && skippedCount == 0) {
      return beforeReport.isHealthy
          ? 'Model cache integrity already healthy'
          : 'Model cache integrity unchanged';
    }
    final actions = <String>[
      if (repairedManifestCount > 0)
        'Repaired $repairedManifestCount model cache '
            '${repairedManifestCount == 1 ? 'manifest' : 'manifests'}',
      if (removedManifestCount > 0)
        'Removed $removedManifestCount stale model cache '
            '${removedManifestCount == 1 ? 'manifest' : 'manifests'}',
      if (skippedCount > 0)
        'Skipped $skippedCount model cache '
            '${skippedCount == 1 ? 'repair' : 'repairs'}',
    ];
    return actions.join(', ');
  }

  Map<String, Object?> toMetadata() {
    return <String, Object?>{
      'repairedManifestCount': repairedManifestCount,
      'removedManifestCount': removedManifestCount,
      'skippedCount': skippedCount,
      'isFullyRepaired': isFullyRepaired,
      'repairedManifestPaths': repairedManifestPaths,
      'removedManifestPaths': removedManifestPaths,
      'skippedPaths': skippedPaths,
      'beforeReport': beforeReport.toMetadata(),
      'afterReport': afterReport.toMetadata(),
      'summaryLabel': summaryLabel,
    };
  }
}

enum ARModelAssetCacheIntegrityIssueCode {
  missingManifest,
  orphanManifest,
  manifestMissingFile,
  byteLengthMismatch,
  contentFingerprintMismatch,
  unsupportedFormat,
}

class ARModelAssetCacheIntegrityIssue {
  const ARModelAssetCacheIntegrityIssue({
    required this.code,
    required this.cacheKey,
    required this.label,
    this.path,
    this.manifestPath,
    this.expected,
    this.actual,
  });

  final ARModelAssetCacheIntegrityIssueCode code;
  final String cacheKey;
  final String label;
  final String? path;
  final String? manifestPath;
  final Object? expected;
  final Object? actual;

  Map<String, Object?> toMetadata() {
    return <String, Object?>{
      'code': code.name,
      'cacheKey': cacheKey,
      'label': label,
      'path': path,
      'manifestPath': manifestPath,
      'expected': expected,
      'actual': actual,
    };
  }
}

class ARModelAssetCacheIntegrityReport {
  const ARModelAssetCacheIntegrityReport({
    required this.stats,
    required this.issues,
  });

  final ARModelAssetCacheStats stats;
  final List<ARModelAssetCacheIntegrityIssue> issues;

  bool get isHealthy => issues.isEmpty;

  int get issueCount => issues.length;

  String get summaryLabel {
    if (isHealthy) {
      return 'Model cache healthy';
    }
    final label = issueCount == 1 ? 'issue' : 'issues';
    return 'Model cache has $issueCount integrity $label';
  }

  int countCode(ARModelAssetCacheIntegrityIssueCode code) {
    return issues.where((issue) => issue.code == code).length;
  }

  Map<String, Object?> toMetadata() {
    return <String, Object?>{
      'schemaVersion': 1,
      'summaryLabel': summaryLabel,
      'isHealthy': isHealthy,
      'issueCount': issueCount,
      'entryCount': stats.entryCount,
      'byteLength': stats.byteLength,
      'issueCounts': <String, Object?>{
        for (final code in ARModelAssetCacheIntegrityIssueCode.values)
          code.name: countCode(code),
      },
      'issues': [
        for (final issue in issues) issue.toMetadata(),
      ],
    };
  }
}
