import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

/// How long one rendered frame took, split the way the engine reports it.
class ARFrameSample {
  const ARFrameSample({
    required this.build,
    required this.raster,
    required this.total,
  });

  final Duration build;
  final Duration raster;
  final Duration total;
}

/// Debug-only performance logging for the AR viewer.
///
/// Frame timings are folded into running averages and, together with the
/// anchor-overlay cost, written to the log at most once per [interval] each,
/// so a busy AR session does not flood the console. Does nothing in release
/// builds. Time and output are injectable so the behaviour is unit-tested.
class ARViewerPerformanceMonitor {
  ARViewerPerformanceMonitor({
    bool? enabled,
    DateTime Function()? now,
    void Function(String message)? log,
    this.interval = const Duration(seconds: 5),
  })  : _enabled = enabled ?? kDebugMode,
        _now = now ?? DateTime.now,
        _log = log ?? _debugPrint;

  static const _tag = '[ARViewerPerf]';

  final Duration interval;
  final bool _enabled;
  final DateTime Function() _now;
  final void Function(String message) _log;

  DateTime? _lastOverlayLogAt;
  DateTime? _lastFrameLogAt;
  int _sampleCount = 0;
  int _buildMicrosTotal = 0;
  int _rasterMicrosTotal = 0;
  int _totalMicrosTotal = 0;
  int _totalMicrosMax = 0;

  static void _debugPrint(String message) => debugPrint(message);

  /// Adds [samples] to the running averages and logs them when [interval]
  /// has passed since the last frame log, then starts a new window.
  void recordFrames(List<ARFrameSample> samples) {
    if (!_enabled || samples.isEmpty) {
      return;
    }
    for (final sample in samples) {
      final totalMicros = sample.total.inMicroseconds;
      _sampleCount++;
      _buildMicrosTotal += sample.build.inMicroseconds;
      _rasterMicrosTotal += sample.raster.inMicroseconds;
      _totalMicrosTotal += totalMicros;
      if (totalMicros > _totalMicrosMax) {
        _totalMicrosMax = totalMicros;
      }
    }

    final now = _now();
    final lastLogAt = _lastFrameLogAt;
    if (lastLogAt != null && now.difference(lastLogAt) < interval) {
      return;
    }
    _lastFrameLogAt = now;
    final samplesInWindow = _sampleCount;
    final averageBuildMs = _buildMicrosTotal / samplesInWindow / 1000;
    final averageRasterMs = _rasterMicrosTotal / samplesInWindow / 1000;
    final averageTotalMs = _totalMicrosTotal / samplesInWindow / 1000;
    final maxTotalMs = _totalMicrosMax / 1000;
    _log(
      '$_tag frame samples=$samplesInWindow '
      'avgBuild=${averageBuildMs.toStringAsFixed(2)}ms '
      'avgRaster=${averageRasterMs.toStringAsFixed(2)}ms '
      'avgTotal=${averageTotalMs.toStringAsFixed(2)}ms '
      'maxTotal=${maxTotalMs.toStringAsFixed(2)}ms',
    );
    _sampleCount = 0;
    _buildMicrosTotal = 0;
    _rasterMicrosTotal = 0;
    _totalMicrosTotal = 0;
    _totalMicrosMax = 0;
  }

  /// Logs what building the anchor overlay cost, at most once per [interval].
  void logOverlay({
    required int totalMemoryCount,
    required int candidateCount,
    required int visibleCount,
    required int renderedCount,
    required Duration projectionDuration,
    required Duration overlayDuration,
  }) {
    if (!_enabled) {
      return;
    }
    final now = _now();
    final lastLogAt = _lastOverlayLogAt;
    if (lastLogAt != null && now.difference(lastLogAt) < interval) {
      return;
    }
    _lastOverlayLogAt = now;
    _log(
      '$_tag anchors total=$totalMemoryCount '
      'candidates=$candidateCount visible=$visibleCount '
      'rendered=$renderedCount '
      'projection=${projectionDuration.inMicroseconds}us '
      'overlayCompose=${overlayDuration.inMicroseconds}us',
    );
  }
}
