import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';

/// [diagnostics] if it belongs to [sessionId], otherwise a fresh record for
/// that session. The diagnostics provider is shared, so it may still hold the
/// numbers of a previous AR session.
ARMemorySceneDiagnostics diagnosticsForSession(
  ARMemorySceneDiagnostics diagnostics, {
  required String sessionId,
  required DateTime startedAt,
}) {
  if (diagnostics.sessionId == sessionId) {
    return diagnostics;
  }
  return ARMemorySceneDiagnostics.sessionStarted(
    sessionId: sessionId,
    startedAt: startedAt,
  );
}

/// The diagnostics to publish after a sync produced [next] while [current]
/// is on record.
///
/// A sync that was only deferred (placement not allowed yet) says nothing new
/// about a scene that already failed, so the earlier failure message stays
/// visible instead of being wiped by a healthy-looking deferred record.
ARMemorySceneDiagnostics diagnosticsKeepingNativeFailure({
  required ARMemorySceneDiagnostics current,
  required ARMemorySceneDiagnostics next,
}) {
  final keepFailure = current.hasNativeSceneFailure &&
      next.isNativePlacementDeferred &&
      !next.hasNativeSceneFailure;
  if (!keepFailure) {
    return next;
  }
  return next.copyWith(
    nativeSceneFailureMessage: current.nativeSceneFailureMessage,
    nativeSceneFailedAt: current.nativeSceneFailedAt,
  );
}
