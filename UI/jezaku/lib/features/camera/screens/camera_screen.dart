import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/services/ar_runtime_permission_service.dart';
import 'package:jejaku/features/ar_viewer/states/ar_capability_providers.dart';
import 'package:jejaku/features/camera/models/capture_minimap_dot.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/models/imported_capture_candidate.dart';
import 'package:jejaku/features/camera/services/capture_import_service.dart';
import 'package:jejaku/features/camera/presentation/camera_presentation.dart';
import 'package:jejaku/features/camera/services/capture_minimap_service.dart';
import 'package:jejaku/features/camera/services/capture_preview_source.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';
import 'package:jejaku/features/camera/widgets/anchor_setup_sheet.dart';
import 'package:jejaku/features/camera/widgets/camera_bottom_controls.dart';
import 'package:jejaku/features/camera/widgets/camera_buttons.dart';
import 'package:jejaku/features/camera/widgets/camera_preview_fallback.dart';
import 'package:jejaku/features/camera/widgets/camera_settings_sheet.dart';
import 'package:jejaku/features/camera/widgets/camera_top_controls.dart';
import 'package:jejaku/features/camera/widgets/import_picker_sheet.dart';
import 'package:jejaku/features/camera/widgets/live_camera_preview.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:jejaku/features/home/states/anchor_providers.dart';
import 'package:jejaku/features/home/widgets/anchor_media_pill.dart';
import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/features/virtual_wall/states/wall_providers.dart';

part 'camera_parts/camera_capture_overlays.dart';
part 'camera_parts/camera_controls.dart';
part 'camera_parts/camera_minimap.dart';
part 'camera_parts/camera_minimap_widgets.dart';
part 'camera_parts/camera_telemetry.dart';

/// The capture camera: live preview with AR memory cards over it, an optional
/// navigation cockpit (telemetry, grid, level, minimap), the shutter, photo
/// import and anchor radius setup.
///
/// The screen owns the camera permission flow and the capture state; the
/// controls and sheets live in `widgets/`, the labels and pure rules in
/// `presentation/camera_presentation.dart` and the live-or-rendered preview
/// choice in `services/capture_preview_source.dart`.
class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> {
  final ARRuntimePermissionService _arPermissionService =
      const ARRuntimePermissionService();
  final GlobalKey<LiveCameraPreviewState> _liveCameraPreviewKey =
      GlobalKey<LiveCameraPreviewState>();
  late Future<ARRuntimePermissions> _arPermissionsFuture;
  bool _didAutoRequestARPermissions = false;
  CameraCockpitState _cockpit = const CameraCockpitState();
  bool _isMinimapExpanded = false;
  _CaptureMinimapFilter _minimapFilter = _CaptureMinimapFilter.all;
  bool _isCaptured = false;
  bool _isCapturing = false;
  double _exposure = 0;

  @override
  void initState() {
    super.initState();
    _arPermissionsFuture = _checkARRuntimePermissions();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _autoRequestARRuntimePermissions();
        ref.read(captureSessionProvider.notifier).clearDraft();
      }
    });
  }

  Future<ARRuntimePermissions> _checkARRuntimePermissions() async {
    final permissions = await _arPermissionService.check();
    if (mounted && permissions.cameraGranted) {
      ref.invalidate(arViewerCapabilitiesProvider);
      ref.invalidate(arViewerSessionPlanProvider);
      ref.invalidate(arViewerSessionConfigProvider);
    }
    return permissions;
  }

  Future<ARRuntimePermissions> _loadARRuntimePermissions() async {
    final permissions = await _arPermissionService.request();
    if (mounted && permissions.cameraGranted) {
      ref.invalidate(arViewerCapabilitiesProvider);
      ref.invalidate(arViewerSessionPlanProvider);
      ref.invalidate(arViewerSessionConfigProvider);
    }
    return permissions;
  }

  void _autoRequestARRuntimePermissions() {
    if (_didAutoRequestARPermissions ||
        !_arPermissionService.usesMobileRuntimePermissions) {
      return;
    }
    _didAutoRequestARPermissions = true;
    unawaited(_requestARRuntimePermissionsAfterFirstFrame());
  }

  Future<void> _requestARRuntimePermissionsAfterFirstFrame() async {
    final current = await _arPermissionService.check();
    if (!mounted || (current.cameraGranted && current.locationGranted)) {
      return;
    }
    setState(() {
      _arPermissionsFuture = _loadARRuntimePermissions();
    });
  }

  void _retryARRuntimePermissions() {
    setState(() {
      _arPermissionsFuture = _loadARRuntimePermissions();
    });
  }

  void _openARRuntimePermissionSettings() {
    unawaited(_arPermissionService.openSettings());
  }

  @override
  Widget build(BuildContext context) {
    final captureSession = ref.watch(captureSessionProvider);
    final anchors = ref.watch(nearbyAnchorsProvider);
    final walls = ref.watch(arWallsProvider);
    final wallLinkedMemoryIds = {
      for (final wall in walls) ...wall.linkedMemoryIds,
    };
    final wallTitles = wallTitlesByMemoryId(walls);
    final projectedObjects = captureProjectedObjects(
      anchors,
      captureSession.previewSnapshot,
    );
    final minimapTop = MediaQuery.sizeOf(context).height < 700 ? 156.0 : 238.0;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: _buildPreview(),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: _CaptureARObjectsOverlay(
                  anchors: projectedObjects,
                  wallTitlesByMemoryId: wallTitles,
                ),
              ),
            ),
            if (_cockpit.isVisible && _cockpit.isGridVisible)
              const Positioned.fill(child: _CameraGrid()),
            if (_cockpit.isVisible && _cockpit.isLevelVisible)
              const Align(
                alignment: Alignment.center,
                child: _LevelIndicator(),
              ),
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: CameraTopControls(
                cockpit: _cockpit,
                onClose: () => Navigator.pop(context),
                onToggleCockpit: () {
                  setState(() => _cockpit = _cockpit.toggled());
                },
                onToggleGrid: () {
                  setState(() {
                    _cockpit = _cockpit.copyWith(
                      isGridVisible: !_cockpit.isGridVisible,
                    );
                  });
                },
                onToggleLevel: () {
                  setState(() {
                    _cockpit = _cockpit.copyWith(
                      isLevelVisible: !_cockpit.isLevelVisible,
                    );
                  });
                },
                onOpenSettings: _showCameraSettings,
              ),
            ),
            if (_cockpit.isVisible)
              Positioned(
                top: 72,
                left: 16,
                right: 16,
                child: _CaptureTelemetry(
                  snapshot: captureSession.previewSnapshot,
                  statusLabel: captureSession.statusLabel,
                ),
              ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 24,
              child: CameraBottomControls(
                showCockpit: _cockpit.isVisible,
                exposure: _exposure,
                anchorPlanLabel: captureSession.anchorPlanLabel,
                isCapturing: _isCapturing,
                isCaptured: _isCaptured,
                onExposureChanged: (value) => setState(() => _exposure = value),
                onCapture: _capture,
                onImport: _showImportPicker,
                onAnchorSetup: _showAnchorSetup,
              ),
            ),
            if (_cockpit.isVisible)
              Positioned(
                top: minimapTop,
                right: 16,
                child: _CaptureMinimap(
                  snapshot: captureSession.previewSnapshot,
                  anchors: anchors,
                  wallLinkedMemoryIds: wallLinkedMemoryIds,
                  wallTitlesByMemoryId: wallTitles,
                  isExpanded: _isMinimapExpanded,
                  selectedFilter: _minimapFilter,
                  onFilterChanged: (filter) {
                    setState(() => _minimapFilter = filter);
                  },
                  onToggle: () {
                    setState(() => _isMinimapExpanded = !_isMinimapExpanded);
                  },
                  onStartTrail: _openMinimapTrail,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreview() {
    return FutureBuilder<ARRuntimePermissions>(
      future: _arPermissionsFuture,
      builder: (context, permissionSnapshot) {
        final permissions = permissionSnapshot.data;
        if (permissions == null) {
          return _buildPreviewFallback(message: 'Preparing camera access');
        }
        if (!permissions.cameraGranted) {
          return _buildPreviewFallback(
            message: permissions.guidanceLabel,
            actionLabel: permissions.shouldOpenSettings
                ? 'Open settings'
                : 'Grant access',
            onAction: permissions.shouldOpenSettings
                ? _openARRuntimePermissionSettings
                : _retryARRuntimePermissions,
          );
        }
        return LiveCameraPreview(
          key: _liveCameraPreviewKey,
          fallback: _buildPreviewFallback(message: 'Preparing camera'),
          errorBuilder: (context, error, retry) => _buildPreviewFallback(
            message: 'Camera unavailable. You can still place a memory '
                'without the live preview.',
            actionLabel: 'Try again',
            onAction: retry,
          ),
          onError: (_) {
            if (!mounted) {
              return;
            }
            setState(() {});
          },
        );
      },
    );
  }

  Widget _buildPreviewFallback({
    String? message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return CameraPreviewFallback(
      isCaptured: _isCaptured,
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  void _capture() {
    if (_isCapturing) {
      return;
    }
    final snapshot = ref.read(captureSessionProvider).previewSnapshot;
    if (needsCalibrationBeforeCapture(snapshot)) {
      _showCalibrationCapturePrompt(snapshot);
      return;
    }

    unawaited(_stageCurrentCapture());
  }

  Future<void> _stageCurrentCapture() async {
    if (_isCapturing) {
      return;
    }
    setState(() => _isCapturing = true);
    final capturedAt = DateTime.now();

    try {
      final sessionController = ref.read(captureSessionProvider.notifier);
      await sessionController.refreshPreviewFromDeviceSensors();
      if (!mounted) {
        return;
      }
      final previewBytes = await captureRenderedPreview(
        captureLive: () => _liveCameraPreviewKey.currentState?.captureJpeg(),
        snapshot: () => ref.read(captureSessionProvider).previewSnapshot,
      );
      if (!mounted) {
        return;
      }
      ref.read(captureSessionProvider.notifier).stageCurrentCapture(
            capturedAt: capturedAt,
            bytes: previewBytes,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _isCaptured = true;
        _isCapturing = false;
      });
      Navigator.pushReplacementNamed(context, AppRoutes.publish);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: const Text(captureFailedMessage),
              action: SnackBarAction(
                label: 'Retry',
                onPressed: _capture,
              ),
            ),
          );
      }
    } finally {
      if (mounted && _isCapturing) {
        setState(() => _isCapturing = false);
      }
    }
  }

  void _showCalibrationCapturePrompt(CaptureSensorSnapshot snapshot) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(calibrationPromptMessage(snapshot)),
          action: SnackBarAction(
            label: 'Capture anyway',
            onPressed: () => unawaited(_stageCurrentCapture()),
          ),
        ),
      );
  }

  void _showCameraSettings() {
    showCameraSettingsSheet(
      context,
      current: _cockpit,
      onChanged: (next) {
        if (mounted) {
          setState(() => _cockpit = next);
        }
      },
    );
  }

  Future<void> _showImportPicker() async {
    final candidates = ref.read(captureImportServiceProvider).recentImports();
    final candidate = await showImportPickerSheet(
      context,
      candidates: candidates,
    );
    if (candidate == null || !mounted) {
      return;
    }
    _stageImportedCapture(candidate);
  }

  void _stageImportedCapture(ImportedCaptureCandidate candidate) {
    ref.read(captureSessionProvider.notifier).stageImportedCapture(
          candidate.snapshot,
          capturedAt: candidate.capturedAt,
        );
    setState(() => _isCaptured = true);
    Navigator.pushReplacementNamed(context, AppRoutes.publish);
  }

  Future<void> _showAnchorSetup() async {
    final preset = await showAnchorSetupSheet(
      context,
      initial: ref.read(captureSessionProvider).anchorPreset,
    );
    if (preset == null || !mounted) {
      return;
    }
    ref.read(captureSessionProvider.notifier).setAnchorPreset(preset);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(anchorSetMessage(preset))),
    );
  }

  void _openMinimapTrail(List<CaptureMinimapDot> dots) {
    final trail = captureTrailSessionFor(
      dots: dots,
      wallTitlesByMemoryId: wallTitlesByMemoryId(ref.read(arWallsProvider)),
    );
    if (trail == null) {
      return;
    }

    Navigator.pushNamed(
      context,
      AppRoutes.arViewer,
      arguments: ARViewerArgs.trail(trail),
    );
  }
}
