import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// No text below [minimumFontSize] sp.
///
/// 9–10 sp HUD micro-labels were hard to read outdoors and ignored the
/// design-system scale; the smallest token is `JzTypography.caption` (11).
/// Use a token. A label that truly cannot grow (for example a digit inside a
/// fixed marker) may opt out with a `// small-text-exempt: <reason>` comment on
/// the line above the `fontSize`.
const minimumFontSize = 11.0;

final _fontSize = RegExp(r'fontSize: (\d+(?:\.\d+)?)(?![\w.])');

void main() {
  test('literal font sizes stay at or above the caption size', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final match = _fontSize.firstMatch(lines[i]);
        if (match == null) continue;
        if (double.parse(match.group(1)!) >= minimumFontSize) continue;
        if (i > 0 && lines[i - 1].contains('small-text-exempt')) continue;
        offenders.add('${entity.path}:${i + 1}: ${lines[i].trim()}');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason: 'Use JzTypography.caption (11) or larger, or add a '
          '`// small-text-exempt: <reason>` comment above:\n'
          '${offenders.join('\n')}',
    );
  });
}
