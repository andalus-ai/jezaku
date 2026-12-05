import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_pose_source_presentation.dart';
import 'package:jejaku/features/ar_viewer/services/ar_pose_status.dart';
import 'package:material_ui/material_ui.dart';

final _now = DateTime.utc(2026, 12, 6, 9);
final _colors = ColorScheme.fromSeed(seedColor: Colors.teal);

ARPoseStatus _status({bool? isTracking, Duration? age}) {
  return ARPoseStatus(
    isTracking: isTracking,
    lastFrameAt: age == null ? null : _now.subtract(age),
    now: _now,
  );
}

void main() {
  group('ARPoseSourcePresentation', () {
    test('live tracking', () {
      final status = _status(
        isTracking: true,
        age: const Duration(milliseconds: 200),
      );

      expect(status.shortLabel, 'AR tracking');
      expect(status.icon, Icons.view_in_ar);
      expect(status.color(_colors), _colors.primary);
    });

    test('relocalizing after tracking was lost', () {
      final status = _status(
        isTracking: false,
        age: const Duration(milliseconds: 200),
      );

      expect(status.shortLabel, 'Relocalizing · GPS');
      expect(status.icon, Icons.center_focus_weak);
      expect(status.color(_colors), _colors.error);
    });

    test('no AR frame yet falls back to GPS without alarm', () {
      final status = _status();

      expect(status.shortLabel, 'GPS fallback');
      expect(status.icon, Icons.explore_outlined);
      expect(status.color(_colors), _colors.tertiary);
    });

    test('a stale pose is flagged as an error', () {
      final status = _status(isTracking: true, age: const Duration(seconds: 5));

      expect(status.shortLabel, 'AR stale · GPS');
      expect(status.icon, Icons.explore_outlined);
      expect(status.color(_colors), _colors.error);
    });
  });
}
