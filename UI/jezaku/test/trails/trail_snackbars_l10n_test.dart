import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/widgets/active_trail_snackbars.dart';
import 'package:jejaku/features/trails/widgets/ar_trail_snackbars.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

ARTrailProgress _progress({
  Set<String> completed = const {'a'},
  bool finished = false,
}) {
  return ARTrailProgress(
    session: ARTrailSession.fromMemoryIds(
      title: 'Old town',
      memoryIds: const ['a', 'b', 'c'],
    ),
    currentMemoryId: 'a',
    completedMemoryIds: completed,
    startedAt: DateTime.utc(2026, 12, 6, 9),
    finishedAt: finished ? DateTime.utc(2026, 12, 6, 10) : null,
  );
}

/// Pumps an app in [language] and hands [show] the messenger and the
/// localizations the way a screen would.
Future<void> _run(
  WidgetTester tester,
  String language,
  void Function(ScaffoldMessengerState, AppLocalizations) show,
) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(language),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: appSupportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => show(ScaffoldMessenger.of(context), context.l10n),
            child: const Text('go'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('go'));
  // Let the snack bar finish sliding in so its action can be tapped.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  group('active trail snack bars', () {
    testWidgets('changed: another trail is active, in English', (tester) async {
      ARTrailProgress? resumed;
      await _run(
        tester,
        'en',
        (messenger, l10n) => showActiveTrailChangedSnackBar(
          messenger: messenger,
          l10n: l10n,
          currentProgress: _progress(),
          onResume: (value) => resumed = value,
        ),
      );
      expect(find.text('Another AR trail is already active.'), findsOneWidget);
      await tester.tap(find.text('Resume'));
      expect(resumed, isNotNull);
    });

    testWidgets('changed: no trail is active, in Indonesian', (tester) async {
      await _run(
        tester,
        'id',
        (messenger, l10n) => showActiveTrailChangedSnackBar(
          messenger: messenger,
          l10n: l10n,
          currentProgress: null,
          onResume: (_) {},
        ),
      );
      expect(find.text('Rute aktif sudah berubah.'), findsOneWidget);
      expect(find.text('Lanjutkan'), findsNothing);
    });

    testWidgets('changed: another trail is active, in Indonesian',
        (tester) async {
      await _run(
        tester,
        'id',
        (messenger, l10n) => showActiveTrailChangedSnackBar(
          messenger: messenger,
          l10n: l10n,
          currentProgress: _progress(),
          onResume: (_) {},
        ),
      );
      expect(find.text('Rute AR lain sedang aktif.'), findsOneWidget);
      expect(find.text('Lanjutkan'), findsOneWidget);
    });

    testWidgets('not ready counts the missing stops', (tester) async {
      await _run(
        tester,
        'en',
        (messenger, l10n) => showActiveTrailNotReadySnackBar(
          messenger: messenger,
          l10n: l10n,
          progress: _progress(completed: {'a'}),
          onResume: (_) {},
        ),
      );
      expect(
        find.text('2 stops left before this trail can be finished.'),
        findsOneWidget,
      );

      await _run(
        tester,
        'en',
        (messenger, l10n) => showActiveTrailNotReadySnackBar(
          messenger: messenger,
          l10n: l10n,
          progress: _progress(completed: {'a', 'b'}),
          onResume: (_) {},
        ),
      );
      expect(
        find.text('1 stop left before this trail can be finished.'),
        findsOneWidget,
      );
    });

    testWidgets('not ready in Indonesian', (tester) async {
      await _run(
        tester,
        'id',
        (messenger, l10n) => showActiveTrailNotReadySnackBar(
          messenger: messenger,
          l10n: l10n,
          progress: _progress(completed: {'a'}),
          onResume: (_) {},
        ),
      );
      expect(
        find.text('Sisa 2 perhentian sebelum rute ini bisa diselesaikan.'),
        findsOneWidget,
      );
    });

    testWidgets('ended offers undo', (tester) async {
      var undone = 0;
      await _run(
        tester,
        'id',
        (messenger, l10n) => showActiveTrailEndedSnackBar(
          messenger: messenger,
          l10n: l10n,
          onUndo: () => undone++,
        ),
      );
      expect(find.text('Rute aktif diakhiri.'), findsOneWidget);
      await tester.tap(find.text('Urungkan'));
      expect(undone, 1);
    });

    testWidgets('restored offers resume', (tester) async {
      await _run(
        tester,
        'id',
        (messenger, l10n) => showActiveTrailRestoredSnackBar(
          messenger: messenger,
          l10n: l10n,
          restoredProgress: _progress(),
          onResume: (_) {},
        ),
      );
      expect(find.text('Rute aktif dipulihkan.'), findsOneWidget);
      expect(find.text('Lanjutkan'), findsOneWidget);
    });
  });

  group('AR trail snack bars', () {
    testWidgets('completion offers to save, in Indonesian', (tester) async {
      var saved = 0;
      await _run(
        tester,
        'id',
        (messenger, l10n) => showARTrailCompletionSnackBar(
          messenger: messenger,
          l10n: l10n,
          unlocks: const [],
          isSaved: false,
          onSave: () => saved++,
        ),
      );
      expect(find.text('Rute selesai.'), findsOneWidget);
      await tester.tap(find.text('Simpan rute'));
      expect(saved, 1);
    });

    testWidgets('completion stays English without localizations',
        (tester) async {
      await _run(
        tester,
        'id',
        (messenger, l10n) => showARTrailCompletionSnackBar(
          messenger: messenger,
          unlocks: const [],
          isSaved: true,
          onSave: null,
        ),
      );
      expect(find.text('Trail completed.'), findsOneWidget);
      expect(find.text('Save trail'), findsNothing);
    });

    testWidgets('saved offers replay', (tester) async {
      var replayed = 0;
      await _run(
        tester,
        'id',
        (messenger, l10n) => showARTrailSavedSnackBar(
          messenger: messenger,
          l10n: l10n,
          unlocks: const [],
          onReplay: () => replayed++,
        ),
      );
      expect(find.text('Rute disimpan.'), findsOneWidget);
      await tester.tap(find.text('Putar ulang'));
      expect(replayed, 1);
    });
  });
}
