import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/hud/ar_hud.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_bottom_panel_sections.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

ARBottomPanelSections _sections({
  bool pending = true,
  bool hasAnchors = true,
  bool dashboard = true,
  bool troubleshooting = false,
  bool focused = false,
  int? journeySteps,
}) {
  return ARBottomPanelSections.of(
    hasAnchors: hasAnchors,
    isWallTrail: false,
    showInfoDashboard: dashboard,
    hasTroubleshooting: troubleshooting,
    hasFocusedAnchor: focused,
    journeyStepCount: journeySteps,
    showCaptureControls: false,
    coachmarkPending: pending,
  );
}

Widget _app(String language, Widget child) {
  return MaterialApp(
    locale: Locale(language),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: appSupportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  group('ARBottomPanelSections.coachmark', () {
    test('shows while pending with frames in view and nothing else to say', () {
      expect(_sections().coachmark, isTrue);
    });

    test('is off once dismissed', () {
      expect(_sections(pending: false).coachmark, isFalse);
    });

    test('is off by default so existing callers do not change', () {
      final s = ARBottomPanelSections.of(
        hasAnchors: true,
        isWallTrail: false,
        showInfoDashboard: true,
        hasTroubleshooting: false,
        hasFocusedAnchor: false,
        journeyStepCount: null,
        showCaptureControls: false,
      );
      expect(s.coachmark, isFalse);
    });

    test('yields to anything that needs attention', () {
      expect(_sections(hasAnchors: false).coachmark, isFalse);
      expect(_sections(troubleshooting: true).coachmark, isFalse);
      expect(_sections(focused: true).coachmark, isFalse);
      expect(_sections(journeySteps: 3).coachmark, isFalse);
      expect(_sections(dashboard: false).coachmark, isFalse);
    });

    test('a one-stop journey does not hide it', () {
      expect(_sections(journeySteps: 1).coachmark, isTrue);
    });
  });

  group('ARCoachmarkStore', () {
    test('defaults to not dismissed', () async {
      SharedPreferences.setMockInitialValues({});
      final store = SharedPreferencesARCoachmarkStore(
        preferences: await SharedPreferences.getInstance(),
      );
      expect(store.isDismissed, isFalse);
    });

    test('a dismissal survives a new store on the same prefs', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      SharedPreferencesARCoachmarkStore(preferences: preferences).isDismissed =
          true;
      expect(
        SharedPreferencesARCoachmarkStore(preferences: preferences).isDismissed,
        isTrue,
      );
    });
  });

  group('arCoachmarkDismissedProvider', () {
    test('dismiss and show flip the state and the store', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(arCoachmarkDismissedProvider), isFalse);

      container.read(arCoachmarkDismissedProvider.notifier).dismiss();
      expect(container.read(arCoachmarkDismissedProvider), isTrue);
      expect(container.read(arCoachmarkStoreProvider).isDismissed, isTrue);

      container.read(arCoachmarkDismissedProvider.notifier).show();
      expect(container.read(arCoachmarkDismissedProvider), isFalse);
      expect(container.read(arCoachmarkStoreProvider).isDismissed, isFalse);
    });

    test('starts from what the store remembers', () {
      final container = ProviderContainer(
        overrides: [
          arCoachmarkStoreProvider.overrideWithValue(
            InMemoryARCoachmarkStore()..isDismissed = true,
          ),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(arCoachmarkDismissedProvider), isTrue);
    });
  });

  group('ARCoachmarkCard', () {
    testWidgets('reads in English and dismisses', (tester) async {
      var dismissed = 0;
      await tester.pumpWidget(
        _app('en', ARCoachmarkCard(onDismiss: () => dismissed++)),
      );
      expect(find.text('Getting started in AR'), findsOneWidget);
      expect(find.textContaining('Move slowly'), findsOneWidget);
      expect(find.textContaining('Tap a frame'), findsOneWidget);
      expect(find.textContaining('other people'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      expect(dismissed, 1);
    });

    testWidgets('reads in Indonesian', (tester) async {
      await tester.pumpWidget(
        _app('id', ARCoachmarkCard(onDismiss: () {})),
      );
      expect(find.text('Mulai di AR'), findsOneWidget);
      expect(find.textContaining('Gerakkan ponsel perlahan'), findsOneWidget);
      expect(find.text('Mengerti'), findsOneWidget);
    });

    testWidgets('is one labelled block for a screen reader', (tester) async {
      await tester.pumpWidget(
        _app('id', ARCoachmarkCard(onDismiss: () {})),
      );
      expect(find.bySemanticsLabel(RegExp('^Mulai di AR')), findsWidgets);
    });

    testWidgets('survives large text without overflowing', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: appSupportedLocales,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 640),
              textScaler: TextScaler.linear(2),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: ARCoachmarkCard(onDismiss: () {}),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('ARHudSettingsSheet tips row', () {
    Widget sheet({VoidCallback? onShowTips}) {
      return _app(
        'id',
        ARHudSettingsSheet(
          initial: const ARHudState(),
          onChanged: (_) {},
          onShowTips: onShowTips,
        ),
      );
    }

    testWidgets('is hidden without a callback', (tester) async {
      await tester.pumpWidget(sheet());
      expect(find.byKey(const ValueKey('ar_hud_show_tips_tile')), findsNothing);
    });

    testWidgets('brings the tips back when tapped', (tester) async {
      var shown = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: appSupportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => ARHudSettingsSheet(
                  initial: const ARHudState(),
                  onChanged: (_) {},
                  onShowTips: () => shown++,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Tampilkan tips AR lagi'), findsOneWidget);
      await tester.ensureVisible(find.text('Tampilkan tips AR lagi'));
      await tester.tap(find.text('Tampilkan tips AR lagi'));
      await tester.pumpAndSettle();
      expect(shown, 1);
      expect(find.text('Tampilkan tips AR lagi'), findsNothing);
    });
  });
}
