import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('app code does not call the low-level calibration registry resolver', () {
    final lib = Directory('lib');
    expect(lib.existsSync(), isTrue, reason: 'Run from UI/jezaku package root.');

    final violations = <String>[];
    final directRegistryResolve = RegExp(
      r'\b(?:profileRegistry|calibrationProfileRegistry|cameraCalibrationRegistry)\s*\.\s*resolve\s*\(',
    );
    final fullyQualifiedResolve = RegExp(
      r'\bARCalibrationProfileRegistry\s*\.\s*resolve\s*\(',
    );

    for (final entity in lib.listSync(recursive: true, followLinks: false)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      if (directRegistryResolve.hasMatch(source) ||
          fullyQualifiedResolve.hasMatch(source)) {
        violations.add(entity.path);
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'Precision-sensitive calibration must not bypass '
          'ARCalibrationRuntimeAccess through ARCalibrationProfileRegistry.resolve. '
          'Resolve a fresh trusted lease and revalidate it immediately before use.',
    );
  });
}
