import 'dart:typed_data';

import 'package:ar_engine/ar_engine.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/ar_viewer/states/ar_capture_provider.dart';
import 'package:jejaku/features/camera/models/capture_anchor_preset.dart';
import 'package:jejaku/features/camera/models/capture_recording_draft.dart';
import 'package:jejaku/features/camera/models/capture_session_state.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/services/ar_capture_diagnostics_cache_store.dart';
import 'package:jejaku/features/camera/services/capture_device_sensor_reader.dart';
import 'package:jejaku/features/camera/services/capture_fix_improvement.dart';
import 'package:jejaku/features/camera/services/capture_metadata_service.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';

export 'package:jejaku/features/camera/models/capture_anchor_preset.dart';
export 'package:jejaku/features/camera/models/capture_recording_draft.dart';
export 'package:jejaku/features/camera/models/capture_session_state.dart';

final captureSessionProvider =
    NotifierProvider<CaptureSessionController, CaptureSessionState>(
  CaptureSessionController.new,
);

/// Owns the capture flow's [CaptureSessionState]: refreshes the live preview
/// readings and stages, updates and clears the draft capture.
class CaptureSessionController extends Notifier<CaptureSessionState> {
  final ARCaptureDiagnosticsMemoryCache _arDiagnosticsCache =
      ARCaptureDiagnosticsMemoryCache(capacity: 8);

  ARCaptureDiagnostics? get latestArDiagnostics => _arDiagnosticsCache.latest;

  Map<String, Object?> get arDiagnosticsCacheSnapshot {
    return _arDiagnosticsCache.toSyncableMap();
  }

  int get arDiagnosticsCacheLength => _arDiagnosticsCache.length;

  @override
  CaptureSessionState build() {
    final snapshot = ref.read(captureMetadataServiceProvider).previewSnapshot();
    _restoreARDiagnosticsCache();
    return CaptureSessionState(previewSnapshot: snapshot);
  }

  void refreshPreview() {
    final snapshot = ref.read(captureMetadataServiceProvider).previewSnapshot();
    state = state.copyWith(previewSnapshot: snapshot);
  }

  Future<CaptureSensorSnapshot> refreshPreviewFromDeviceSensors() async {
    final current = state.previewSnapshot;
    final reader = ref.read(captureDeviceSensorReaderProvider);
    final locationFuture = reader.readLocationFix(current);
    final orientationFuture = reader.readOrientationFix(current);
    final location = await locationFuture;
    final orientation = await orientationFuture;
    if (!ref.mounted) {
      return current;
    }

    final resolvedLocation = location ??
        CaptureLocationFix(
          latitude: current.latitude,
          longitude: current.longitude,
          altitudeMeters: current.altitudeMeters,
          gpsAccuracyMeters: current.gpsAccuracyMeters,
          altitudeAccuracyMeters: current.altitudeAccuracyMeters,
        );
    final resolvedOrientation = orientation ??
        CaptureOrientationFix(
          headingDegrees: current.headingDegrees,
          pitchDegrees: current.pitchDegrees,
          rollDegrees: current.rollDegrees,
          headingSpreadDegrees: current.headingSpreadDegrees,
        );
    final snapshot = ref.read(captureMetadataServiceProvider).previewSnapshot(
          location: resolvedLocation,
          orientation: resolvedOrientation,
          gpsAccuracyMeters: resolvedLocation.gpsAccuracyMeters,
        );
    final enrichedSnapshot = snapshot.copyWith(
      // The service is always handed a resolved fix here (the previous
      // coordinates when the read failed), so only a real read counts as a
      // device location; a failed read keeps the previous origin.
      locationOrigin: location != null
          ? CaptureLocationOrigin.device
          : current.locationOrigin,
      anchorType: current.anchorType,
      captureSource: captureSourceFor(
        hasDeviceLocation: location != null,
        hasDeviceOrientation: orientation != null,
        fallbackSource: current.captureSource,
      ),
    );
    if (!ref.mounted) {
      return enrichedSnapshot;
    }
    state = state.copyWith(previewSnapshot: enrichedSnapshot);
    return enrichedSnapshot;
  }

  void stageCurrentCapture({DateTime? capturedAt, Uint8List? bytes}) {
    state = state.copyWith(
      capturedSnapshot: state.previewSnapshot,
      capturedBytes: bytes == null ? null : Uint8List.fromList(bytes),
      recordingDraft: null,
      capturedAt: capturedAt ?? DateTime.now(),
      draftSource: CaptureDraftSource.camera,
      localPose: null,
      arDiagnostics: null,
    );
  }

  void stageImportedCapture(
    CaptureSensorSnapshot snapshot, {
    required DateTime capturedAt,
  }) {
    state = state.copyWith(
      capturedSnapshot: snapshot,
      capturedBytes: null,
      recordingDraft: null,
      capturedAt: capturedAt,
      draftSource: CaptureDraftSource.importedPhoto,
      localPose: null,
      arDiagnostics: null,
    );
  }

  void stageARSnapshot({
    required DateTime capturedAt,
    Uint8List? bytes,
    AnchorLocalPose? localPose,
    Map<String, Object?>? arDiagnostics,
  }) {
    final captureSource = state.previewSnapshot.captureSource;
    final snapshot = state.previewSnapshot.copyWith(
      anchorType: 'AR viewer geo/orientation',
      captureSource: 'AR snapshot + $captureSource',
    );
    final normalizedDiagnostics = _cacheARDiagnostics(arDiagnostics);
    state = state.copyWith(
      capturedSnapshot: snapshot,
      capturedBytes: bytes == null ? null : Uint8List.fromList(bytes),
      recordingDraft: null,
      capturedAt: capturedAt,
      draftSource: CaptureDraftSource.arSnapshot,
      localPose: localPose,
      arDiagnostics: normalizedDiagnostics,
    );
  }

  void stageARRecording({
    required DateTime capturedAt,
    required String filePath,
    required Duration duration,
    required int frameCount,
    int? targetFps,
    int? videoBitrateKbps,
    String? outputFormat,
    bool includesUIOverlay = true,
    bool includesAudio = false,
    int? fileSizeBytes,
    Map<String, Object?>? arDiagnostics,
    Uint8List? posterBytes,
  }) {
    // The viewer keeps the still it took as the recording stopped.
    final poster =
        posterBytes ?? ref.read(arViewerCaptureProvider).latestRecordingPoster;
    final captureSource = state.previewSnapshot.captureSource;
    final snapshot = state.previewSnapshot.copyWith(
      anchorType: 'AR screen recording geo/orientation',
      captureSource: 'AR screen recording + $captureSource',
    );
    final normalizedDiagnostics = _cacheARDiagnostics(arDiagnostics);
    state = state.copyWith(
      capturedSnapshot: snapshot,
      capturedBytes: null,
      recordingDraft: CaptureRecordingDraft(
        filePath: filePath,
        duration: duration,
        frameCount: frameCount,
        targetFps: targetFps,
        videoBitrateKbps: videoBitrateKbps,
        outputFormat: outputFormat,
        includesUIOverlay: includesUIOverlay,
        includesAudio: includesAudio,
        fileSizeBytes: fileSizeBytes,
        arDiagnostics: normalizedDiagnostics,
        posterBytes: poster == null ? null : Uint8List.fromList(poster),
      ),
      capturedAt: capturedAt,
      draftSource: CaptureDraftSource.arRecording,
      localPose: null,
      arDiagnostics: normalizedDiagnostics,
    );
  }

  void clearArDiagnosticsCache() {
    _arDiagnosticsCache.clear();
    ref.read(arCaptureDiagnosticsCacheStoreProvider).clearCache();
  }

  void setAnchorPreset(CaptureAnchorPreset preset) {
    state = state.copyWith(anchorPreset: preset);
  }

  /// Reads the GPS again and, when the new fix is more accurate and still the
  /// same place, stores it on the staged capture. See [decideFixImprovement].
  Future<FixImprovementOutcome> improveStagedLocationFix() async {
    final staged = state.capturedSnapshot;
    if (staged == null) {
      return FixImprovementOutcome.noReference;
    }
    final fresh =
        await ref.read(captureDeviceSensorReaderProvider).readLocationFix(
              staged,
            );
    if (!ref.mounted) {
      return FixImprovementOutcome.unavailable;
    }
    // The capture can be cleared or replaced while the GPS settles.
    final current = state.capturedSnapshot;
    if (current == null) {
      return FixImprovementOutcome.noReference;
    }
    final decision = decideFixImprovement(staged: current, fresh: fresh);
    final improved = decision.snapshot;
    if (improved != null) {
      state = state.copyWith(capturedSnapshot: improved);
    }
    return decision.outcome;
  }

  /// Overwrites the reported GPS accuracy. For tests only: the app never
  /// edits an accuracy by hand, it re-measures (see
  /// [improveStagedLocationFix]).
  @visibleForTesting
  void updateGpsAccuracy(double gpsAccuracyMeters) {
    state = state.copyWith(
      previewSnapshot: state.previewSnapshot.copyWith(
        gpsAccuracyMeters: gpsAccuracyMeters,
      ),
      capturedSnapshot: state.capturedSnapshot?.copyWith(
        gpsAccuracyMeters: gpsAccuracyMeters,
      ),
    );
  }

  void updatePreviewPose({
    double? latitude,
    double? longitude,
    double? altitudeMeters,
    double? altitudeAccuracyMeters,
    double? gpsAccuracyMeters,
    double? headingDegrees,
    double? pitchDegrees,
    double? rollDegrees,
    String? captureSource,
  }) {
    state = state.copyWith(
      previewSnapshot: state.previewSnapshot.copyWith(
        latitude: latitude,
        longitude: longitude,
        altitudeMeters: altitudeMeters,
        altitudeAccuracyMeters: altitudeAccuracyMeters,
        gpsAccuracyMeters: gpsAccuracyMeters,
        headingDegrees: headingDegrees,
        pitchDegrees: pitchDegrees,
        rollDegrees: rollDegrees,
        captureSource: captureSource,
        // A live position update is a real fix; heading-only updates are not.
        locationOrigin: latitude != null && longitude != null
            ? CaptureLocationOrigin.device
            : null,
      ),
    );
  }

  void clearDraft() {
    state = state.copyWith(
      capturedSnapshot: null,
      capturedBytes: null,
      recordingDraft: null,
      capturedAt: null,
      draftSource: CaptureDraftSource.camera,
      anchorPreset: CaptureAnchorPreset.standard,
      localPose: null,
      arDiagnostics: null,
    );
  }

  Map<String, Object?>? _cacheARDiagnostics(Object? payload) {
    final normalized = ARCaptureDiagnostics.tryNormalizeSyncableMap(payload);
    final diagnostics = ARCaptureDiagnostics.tryFromMap(normalized);
    if (diagnostics != null) {
      _arDiagnosticsCache.put(diagnostics);
      ref
          .read(arCaptureDiagnosticsCacheStoreProvider)
          .saveCache(_arDiagnosticsCache);
    }
    return normalized;
  }

  void _restoreARDiagnosticsCache() {
    final restoredCache =
        ref.read(arCaptureDiagnosticsCacheStoreProvider).loadCache();
    _arDiagnosticsCache
      ..clear()
      ..putAll(restoredCache.values);
  }
}
