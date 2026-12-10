part of '../ar_memory_scene_diagnostics.dart';

/// Read-only status and readiness labels derived from [ARMemorySceneDiagnostics].
///
/// Kept apart from the data class so presentation strings live in one place.
extension ARMemorySceneDiagnosticsStatusLabels on ARMemorySceneDiagnostics {
  String get sessionHealthHudLabel {
    return sessionHealthAssessment?.hudLabel ?? 'AR waiting';
  }

  String get sessionHealthStatusLabel {
    return sessionHealthAssessment?.statusLabel ??
        'No runtime health sample yet';
  }

  String get sessionHealthDetailLabel {
    return sessionHealthAssessment?.detailLabel ??
        'Runtime AR tracking has not reported yet';
  }

  ARSessionHealthGuidance? get sessionHealthGuidance {
    return sessionHealthAssessment?.primaryGuidance;
  }

  ARSessionReadiness? get sessionReadiness {
    return sessionHealthAssessment?.readiness;
  }

  bool get isSessionReadyForPlacement =>
      sessionHealthAssessment?.canPlaceAnchors ?? false;

  ARSessionReadiness? get nativePlacementReadiness {
    return sessionReadiness ?? _nativePlacementReadiness;
  }

  bool get isNativePlacementDeferred {
    final readiness = nativePlacementReadiness;
    return readiness != null && !readiness.canPlaceAnchors;
  }

  String get sessionReadinessLabel {
    final readiness = sessionReadiness;
    if (readiness == null) {
      return 'AR readiness pending';
    }
    if (readiness.isReady) {
      return 'Ready for placement';
    }
    return '${readiness.levelLabel}: ${readiness.label}';
  }

  String get nativePlacementStatusLabel {
    final readiness = nativePlacementReadiness;
    if (readiness == null) {
      return 'Waiting for AR placement readiness';
    }
    if (readiness.canPlaceAnchors) {
      return 'Native placement ready';
    }
    return 'Placement paused: ${readiness.label}';
  }

  String get nativeSceneFailureStatusLabel {
    final message =
        nativeSceneFailureMessage ?? 'Unknown native scene sync error';
    if (!hasNativeSceneFailure) {
      return 'No native scene sync error';
    }
    final failedAt = nativeSceneFailedAt;
    if (failedAt == null) {
      return 'Native scene sync failed: $message';
    }
    return 'Native scene sync failed ${_formatUtcDateTime(failedAt)}: '
        '$message';
  }

  String get sessionHealthGuidanceLabel {
    final guidance = sessionHealthGuidance;
    if (guidance == null) {
      return 'No runtime guidance available';
    }
    return '${guidance.actionLabel}: ${guidance.message}';
  }

  String get hudStatusLabel {
    if (hasNativeSceneFailure) {
      return 'Scene error';
    }
    if (!hasSyncedScene) {
      return 'Scene pending';
    }
    if (hasCloudAnchorFailures) {
      final count = affectedCloudAnchorMemoryIds.length;
      return '$count AR ${count == 1 ? 'issue' : 'issues'}';
    }
    if (hasSessionConfigDowngrades && hasSyncedScene) {
      final count = unsupportedSessionFeatureKeys.length;
      return '$count AR ${count == 1 ? 'limit' : 'limits'}';
    }
    if (hasCloudAnchorRetryScheduled) {
      return 'Retry ${_formatDelay(nextCloudAnchorRetryDelay!)}';
    }
    final anchorLabel = activeMemoryCount == 1 ? 'anchor' : 'anchors';
    return '$activeMemoryCount native $anchorLabel';
  }

  String get detailStatusLabel {
    if (hasNativeSceneFailure) {
      return nativeSceneFailureStatusLabel;
    }
    if (!hasSyncedScene) {
      return 'Native scene waiting for first sync';
    }
    final changes = sceneChangeCount == 1 ? 'change' : 'changes';
    final cloudFailures = affectedCloudAnchorMemoryIds.length;
    if (cloudFailures > 0) {
      final failureLabel =
          cloudFailures == 1 ? 'anchor issue' : 'anchor issues';
      return '$activeMemoryCount active, $cloudFailures cloud $failureLabel';
    }
    if (hasSessionConfigDowngrades) {
      final count = unsupportedSessionFeatureKeys.length;
      final featureLabel = count == 1 ? 'feature' : 'features';
      return '$activeMemoryCount active, $count native $featureLabel disabled';
    }
    return '$activeMemoryCount active, $sceneChangeCount scene $changes';
  }

  String get syncStatusLabel {
    if (hasNativeSceneFailure) {
      return nativeSceneFailureStatusLabel;
    }
    final syncedAt = lastSyncedAt;
    if (syncedAt == null) {
      return 'Waiting for first native sync';
    }
    return 'Synced ${_formatUtcDateTime(syncedAt)}';
  }

  String get sceneChangeLabel {
    return '$activeMemoryCount active, $addedMemoryCount added, '
        '$updatedMemoryCount updated, $removedMemoryCount removed';
  }

  String get cloudAnchorStatusLabel {
    final recordCount = cloudAnchorRecordMemoryIds.length;
    if (!cloudAnchorsEnabled) {
      if (recordCount == 0) {
        return 'Cloud anchors unavailable';
      }
      final anchorLabel = recordCount == 1 ? 'anchor' : 'anchors';
      return '$recordCount cloud $anchorLabel unsupported';
    }

    final affectedCount = affectedCloudAnchorMemoryIds.length;
    if (affectedCount > 0) {
      final anchorLabel = affectedCount == 1 ? 'anchor needs' : 'anchors need';
      return '$affectedCount cloud $anchorLabel attention';
    }

    if (recordCount == 0) {
      return 'No cloud anchors stored';
    }

    return '${resolvedCloudAnchorMemoryIds.length}/$recordCount '
        'cloud anchors resolved';
  }

  String get retryStatusLabel {
    if (!hasCloudAnchorRetryScheduled) {
      return 'No retry scheduled';
    }
    return 'Retry in ${_formatDelay(nextCloudAnchorRetryDelay!)} '
        '(attempt $cloudAnchorRetryAttempt)';
  }

  String get maintenanceStatusLabel {
    final maintenanceAt = nextCloudAnchorMaintenanceAt;
    if (maintenanceAt == null) {
      return 'No maintenance scheduled';
    }
    return 'Maintenance scheduled ${_formatUtcDateTime(maintenanceAt)}';
  }

  String get sessionConfigStatusLabel {
    if (!hasSessionConfigDowngrades) {
      return 'Native config fully supported';
    }
    final labels = unsupportedSessionFeatureLabels.toList()..sort();
    if (labels.length == 1) {
      return '${labels.single} disabled by device support';
    }
    final visibleLabels = labels.take(3).join(', ');
    final hiddenCount = labels.length - 3;
    final suffix = hiddenCount > 0 ? ', +$hiddenCount more' : '';
    return '${labels.length} native features disabled: $visibleLabels$suffix';
  }

  String get sessionStatusLabel {
    final startedAt = sessionStartedAt;
    if (sessionId == null || startedAt == null) {
      return 'No active AR viewer session';
    }
    final syncState = hasSyncedScene ? 'synced' : 'pending sync';
    return 'Started ${_formatUtcDateTime(startedAt)} ($syncState)';
  }

  String get refreshActionLabel {
    if (hasNativeSceneFailure) {
      return 'Retry scene sync';
    }
    final hasExpired = expiredCloudAnchorMemoryIds.isNotEmpty ||
        cloudAnchorResolutionFailureReasons.values.any(
          (reason) =>
              reason == ARMemoryCloudAnchorResolutionFailureReason.expired,
        );
    if (hasExpired) {
      return 'Renew cloud anchors';
    }

    final hasHostingIssue = failedCloudAnchorHostMemoryIds.isNotEmpty ||
        cloudAnchorHostingFailureReasons.isNotEmpty;
    final hasResolutionIssue = unresolvedCloudAnchorMemoryIds.isNotEmpty ||
        cloudAnchorResolutionFailureReasons.values.any(
          (reason) =>
              reason != ARMemoryCloudAnchorResolutionFailureReason.expired &&
              reason !=
                  ARMemoryCloudAnchorResolutionFailureReason
                      .unsupportedCapability,
        );
    if (hasHostingIssue && hasResolutionIssue) {
      return 'Retry cloud anchors';
    }
    if (hasHostingIssue) {
      return 'Retry cloud hosting';
    }
    if (hasResolutionIssue) {
      return 'Retry cloud resolve';
    }
    if (hasCloudAnchorRetryScheduled) {
      return 'Run cloud retry now';
    }
    return 'Refresh scene';
  }
}
