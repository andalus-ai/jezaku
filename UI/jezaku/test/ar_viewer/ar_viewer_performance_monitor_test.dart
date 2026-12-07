import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/services/ar_viewer_performance_monitor.dart';

ARFrameSample _frame({int build = 2, int raster = 4, int total = 10}) {
  return ARFrameSample(
    build: Duration(milliseconds: build),
    raster: Duration(milliseconds: raster),
    total: Duration(milliseconds: total),
  );
}

class _Harness {
  _Harness({bool enabled = true}) {
    monitor = ARViewerPerformanceMonitor(
      enabled: enabled,
      now: () => now,
      log: logs.add,
    );
  }

  late final ARViewerPerformanceMonitor monitor;
  final logs = <String>[];
  DateTime now = DateTime.utc(2026, 5, 28, 12);

  void advance(Duration by) => now = now.add(by);

  void overlay({int rendered = 3}) {
    monitor.logOverlay(
      totalMemoryCount: 10,
      candidateCount: 5,
      visibleCount: 4,
      renderedCount: rendered,
      projectionDuration: const Duration(microseconds: 120),
      overlayDuration: const Duration(microseconds: 80),
    );
  }
}

void main() {
  group('recordFrames', () {
    test('logs averages and the worst frame on the first batch', () {
      final h = _Harness();

      h.monitor.recordFrames([
        _frame(build: 2, raster: 4, total: 10),
        _frame(build: 4, raster: 8, total: 30),
      ]);

      expect(h.logs, [
        '[ARViewerPerf] frame samples=2 avgBuild=3.00ms avgRaster=6.00ms '
            'avgTotal=20.00ms maxTotal=30.00ms',
      ]);
    });

    test('stays quiet inside the interval but keeps counting', () {
      final h = _Harness();
      h.monitor.recordFrames([_frame(total: 10)]);
      h.logs.clear();

      h.advance(const Duration(seconds: 2));
      h.monitor.recordFrames([_frame(total: 20)]);
      expect(h.logs, isEmpty);

      h.advance(const Duration(seconds: 3));
      h.monitor.recordFrames([_frame(total: 30)]);

      expect(h.logs, hasLength(1));
      expect(h.logs.single, contains('samples=2 '));
      expect(h.logs.single, contains('avgTotal=25.00ms'));
      expect(h.logs.single, contains('maxTotal=30.00ms'));
    });

    test('starts a fresh window after logging', () {
      final h = _Harness();
      h.monitor.recordFrames([_frame(total: 100)]);
      h.logs.clear();

      h.advance(const Duration(seconds: 5));
      h.monitor.recordFrames([_frame(total: 8)]);

      expect(h.logs.single, contains('samples=1 '));
      expect(h.logs.single, contains('maxTotal=8.00ms'));
    });

    test('ignores an empty batch', () {
      final h = _Harness();

      h.monitor.recordFrames(const []);

      expect(h.logs, isEmpty);
    });

    test('logs nothing when disabled', () {
      final h = _Harness(enabled: false);

      h.monitor.recordFrames([_frame()]);
      h.overlay();

      expect(h.logs, isEmpty);
    });
  });

  group('logOverlay', () {
    test('reports counts and timings in microseconds', () {
      final h = _Harness();

      h.overlay();

      expect(h.logs, [
        '[ARViewerPerf] anchors total=10 candidates=5 visible=4 rendered=3 '
            'projection=120us overlayCompose=80us',
      ]);
    });

    test('is rate limited independently of frame logging', () {
      final h = _Harness();
      h.monitor.recordFrames([_frame()]);
      h.overlay();
      expect(h.logs, hasLength(2));

      h.advance(const Duration(seconds: 1));
      h.overlay(rendered: 9);
      expect(h.logs, hasLength(2));

      h.advance(const Duration(seconds: 4));
      h.overlay(rendered: 9);
      expect(h.logs, hasLength(3));
      expect(h.logs.last, contains('rendered=9'));
    });
  });
}
