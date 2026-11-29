import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Keeps corner radii, spacing and type sizes on the design-system scales
/// (`JzRadius`, `JzSpacing`, `JzTypography`).
///
/// A literal such as `BorderRadius.circular(8)` is an unnamed copy of a token
/// value; use `JzRadius.sm` so a design-system change reaches every screen.
/// The same goes for padding and gaps: `EdgeInsets.all(16)` is
/// `EdgeInsets.all(JzSpacing.lg)`, and a lone `SizedBox(height: 8)` gap is
/// `SizedBox(height: JzSpacing.sm)`. A `SizedBox` with both dimensions or a
/// child is a size, not a gap, and is never flagged.
///
/// Font sizes follow the same rule: `fontSize: 12` is
/// `fontSize: JzTypography.label`.
///
/// Values off the scale (3, 5, 6, 10, 18, 99 …) are not flagged — decide
/// whether they should snap to a token before touching them.
///
/// Exempt until the library that owns them can import `jezaku_ds` or a size
/// ceiling allows it:
/// * `part of` files (they share their library's imports; add the import to
///   the owning library, then migrate the part);
/// * [exemptFiles].
const exemptFiles = <String>{
  // At its size-guard ceiling: one more import line would breach it. Migrate
  // when the file is next split.
  'lib/features/ar_viewer/screens/ar_viewer_screen.dart',
};

final _tokenRadius = RegExp(r'BorderRadius\.circular\((4|8|12|16|24|999)\)');

final _fontSize = RegExp(r'fontSize: (11|12|14|16|20|28|36)(?![\w.])');

final _insetsStart = RegExp(r'EdgeInsets\.(?:all|symmetric|only)\(');
final _gapStart = RegExp(r'SizedBox\(\s*(?:width|height):\s*');
final _spacingNumber = RegExp(r'(?<![\w.])(2|4|8|12|16|24|32|48)(?![\w.])');

/// The text between the parenthesis opened just before [start] and its match.
String _arguments(String source, int start) {
  var depth = 1;
  var i = start;
  while (depth > 0 && i < source.length) {
    final c = source[i];
    if (c == '(') depth++;
    if (c == ')') depth--;
    i++;
  }
  return source.substring(start, i - 1);
}

int _lineOf(String source, int offset) =>
    '\n'.allMatches(source.substring(0, offset)).length + 1;

Iterable<(String, String)> _checkedSources() sync* {
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) {
      continue;
    }
    final path = entity.path.replaceAll(r'\', '/');
    if (exemptFiles.contains(path)) {
      continue;
    }
    final source = entity.readAsStringSync();
    if (RegExp(r'^part of ', multiLine: true).hasMatch(source)) {
      continue;
    }
    yield (path, source);
  }
}

void main() {
  test('corner radii on the design-system scale use JzRadius', () {
    final offenders = <String>[];
    for (final (path, source) in _checkedSources()) {
      final lines = source.split('\n');
      for (var i = 0; i < lines.length; i++) {
        if (_tokenRadius.hasMatch(lines[i])) {
          offenders.add('$path:${i + 1}: ${lines[i].trim()}');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason: 'Use JzRadius.xs/sm/md/lg/xl/pill:\n${offenders.join('\n')}',
    );
  });

  test('padding and gaps on the design-system scale use JzSpacing', () {
    final offenders = <String>[];
    for (final (path, source) in _checkedSources()) {
      for (final m in _insetsStart.allMatches(source)) {
        final args = _arguments(source, m.end);
        if (_spacingNumber.hasMatch(args)) {
          offenders.add('$path:${_lineOf(source, m.start)}: '
              '${m.group(0)}$args)');
        }
      }
      for (final m in _gapStart.allMatches(source)) {
        final args = _arguments(source, m.start + 'SizedBox('.length);
        final lone = RegExp(r'^\s*(?:width|height):\s*(?:2|4|8|12|16|24|32|48)'
            r',?\s*$');
        if (lone.hasMatch(args)) {
          offenders.add('$path:${_lineOf(source, m.start)}: SizedBox($args)');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason: 'Use JzSpacing.xxs/xs/sm/md/lg/xl/xxl/xxxl:\n'
          '${offenders.join('\n')}',
    );
  });

  test('type sizes on the design-system scale use JzTypography', () {
    final offenders = <String>[];
    for (final (path, source) in _checkedSources()) {
      final lines = source.split('\n');
      for (var i = 0; i < lines.length; i++) {
        if (_fontSize.hasMatch(lines[i])) {
          offenders.add('$path:${i + 1}: ${lines[i].trim()}');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason: 'Use JzTypography.caption/label/body/bodyLarge/title/headline/'
          'display:\n${offenders.join('\n')}',
    );
  });
}
