import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_health.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/presentation/anchor_health_text.dart';
import 'package:jejaku/features/home/widgets/anchor_health_chip.dart';
import 'package:jejaku/features/home/widgets/anchor_list_tile.dart';
import 'package:jejaku/features/home/widgets/memory_empty_state.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

AnchorMemory _anchor({
  double accuracy = 3,
  double correctionEast = 0,
  double heading = 90,
  bool isPrivate = false,
}) {
  return AnchorMemory(
    id: 'm1',
    title: 'Old town frame',
    caption: 'By the clock tower',
    distanceLabel: '12 m',
    capturedAgo: 'Just now',
    locationLabel: '-6.9, 107.6',
    latitude: -6.9,
    longitude: 107.6,
    reactions: 0,
    isPrivate: isPrivate,
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: 700,
      headingDegrees: heading,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: accuracy,
      anchorType: 'Hybrid geo/orientation',
      captureSource: 'GPS + compass + gyro',
      correctionEastMeters: correctionEast,
    ),
  );
}

Widget _app(Widget child, String language) {
  return MaterialApp(
    locale: Locale(language),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: appSupportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

Widget _scoped(Widget child, String language) {
  return ProviderScope(child: _app(child, language));
}

void main() {
  group('AnchorHealth', () {
    test('picks the same state the English label always did', () {
      expect(_anchor(accuracy: 2).health, AnchorHealth.highPrecision);
      expect(_anchor(accuracy: 2).anchorHealthLabel, 'High precision');
      expect(_anchor(accuracy: 6).health, AnchorHealth.goodPrecision);
      expect(_anchor(accuracy: 6).anchorHealthLabel, 'Good precision');
      expect(_anchor(accuracy: 20).health, AnchorHealth.needsCalibration);
      expect(_anchor(accuracy: 20).anchorHealthLabel, 'Needs calibration');
      expect(
        _anchor(accuracy: 20, correctionEast: 1.5).health,
        AnchorHealth.calibrated,
      );
      expect(
        _anchor(accuracy: 20, correctionEast: 1.5).anchorHealthLabel,
        'Calibrated',
      );
    });

    test('a bad compass reading needs calibration even with a good fix', () {
      final anchor = _anchor(accuracy: 2, heading: double.nan);
      expect(anchor.health, AnchorHealth.needsCalibration);
    });

    test('capture metadata keeps its English quality label', () {
      expect(_anchor(accuracy: 2).captureMetadata.qualityLabel,
          'High precision');
      expect(_anchor(accuracy: 6).captureMetadata.qualityLabel,
          'Good precision');
      expect(_anchor(accuracy: 20).captureMetadata.qualityLabel,
          'Needs calibration');
    });
  });

  group('AnchorHealthChip', () {
    testWidgets('reads in English', (tester) async {
      await tester.pumpWidget(
        _app(AnchorHealthChip(anchor: _anchor(accuracy: 6)), 'en'),
      );
      expect(find.text('Good precision'), findsOneWidget);
    });

    testWidgets('reads every state in Indonesian', (tester) async {
      final expected = {
        AnchorHealth.needsCalibration: 'Perlu kalibrasi',
        AnchorHealth.calibrated: 'Terkalibrasi',
        AnchorHealth.highPrecision: 'Presisi tinggi',
        AnchorHealth.goodPrecision: 'Presisi baik',
      };
      late AppLocalizations l10n;
      await tester.pumpWidget(
        _app(
          Builder(builder: (context) {
            l10n = context.l10n;
            return const SizedBox.shrink();
          }),
          'id',
        ),
      );
      for (final entry in expected.entries) {
        expect(entry.key.label(l10n), entry.value);
      }
      expect(expected.length, AnchorHealth.values.length);

      await tester.pumpWidget(
        _app(AnchorHealthChip(anchor: _anchor(accuracy: 2)), 'id'),
      );
      expect(find.text('Presisi tinggi'), findsOneWidget);
    });
  });

  group('AnchorListTile', () {
    testWidgets('names the lock icon for a private memory', (tester) async {
      await tester.pumpWidget(
        _scoped(
          AnchorListTile(anchor: _anchor(isPrivate: true)),
          'id',
        ),
      );
      expect(find.bySemanticsLabel(RegExp('Pribadi')), findsWidgets);
      expect(find.text('Presisi tinggi'), findsOneWidget);
    });

    testWidgets('has no lock label on a public memory', (tester) async {
      await tester.pumpWidget(
        _scoped(AnchorListTile(anchor: _anchor()), 'en'),
      );
      expect(find.byIcon(Icons.lock), findsNothing);
      expect(find.text('High precision'), findsOneWidget);
    });
  });

  group('MemoryEmptyState', () {
    Widget state({
      required bool hasAny,
      VoidCallback? onCapture,
      VoidCallback? onReset,
    }) {
      return MemoryEmptyState(
        hasAnyMemories: hasAny,
        onCapture: onCapture ?? () {},
        onResetFilter: onReset ?? () {},
      );
    }

    testWidgets('invites the first capture in English', (tester) async {
      var captured = 0;
      await tester.pumpWidget(
        _app(state(hasAny: false, onCapture: () => captured++), 'en'),
      );
      expect(find.text('No memories yet'), findsOneWidget);
      expect(find.text('Capture a memory'), findsOneWidget);
      await tester.tap(find.text('Capture a memory'));
      expect(captured, 1);
    });

    testWidgets('offers a way back from a filter in English', (tester) async {
      var reset = 0;
      await tester.pumpWidget(
        _app(state(hasAny: true, onReset: () => reset++), 'en'),
      );
      expect(find.text('Nothing matches this filter'), findsOneWidget);
      expect(
        find.text('Try another filter to see your other memories.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Show all'));
      expect(reset, 1);
    });

    testWidgets('reads in Indonesian', (tester) async {
      await tester.pumpWidget(_app(state(hasAny: false), 'id'));
      expect(find.text('Belum ada kenangan'), findsOneWidget);
      expect(find.text('Abadikan kenangan'), findsOneWidget);

      await tester.pumpWidget(_app(state(hasAny: true), 'id'));
      expect(find.text('Tidak ada yang cocok dengan saringan ini'),
          findsOneWidget);
      expect(find.text('Tampilkan semua'), findsOneWidget);
    });

    testWidgets('is announced as one block', (tester) async {
      await tester.pumpWidget(_app(state(hasAny: false), 'id'));
      expect(
        find.bySemanticsLabel(RegExp('^Belum ada kenangan\\. Ambil foto')),
        findsOneWidget,
      );
    });
  });
}
