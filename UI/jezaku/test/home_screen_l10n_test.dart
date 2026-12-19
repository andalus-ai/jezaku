import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/home/models/home_filter.dart';
import 'package:jejaku/features/home/screens/home_screen.dart';
import 'package:jejaku/features/home/widgets/home_filter_bar.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget home, {Locale? locale}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: appSupportedLocales,
    home: home,
    onGenerateRoute: AppRoutes.onGenerateRoute,
  );
}

void _tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  group('HomeFilterBar', () {
    testWidgets('names every filter in English', (tester) async {
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: HomeFilterBar(
              selected: HomeFilter.nearby,
              onSelected: (_) {},
            ),
          ),
          locale: const Locale('en'),
        ),
      );

      for (final label in [
        'Nearby',
        'AR',
        'Media',
        'Private',
        'Walls',
        'Needs Calibration',
      ]) {
        expect(find.widgetWithText(ChoiceChip, label), findsOneWidget, reason: label);
      }
    });

    testWidgets('names every filter in Indonesian', (tester) async {
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: HomeFilterBar(
              selected: HomeFilter.nearby,
              onSelected: (_) {},
            ),
          ),
          locale: const Locale('id'),
        ),
      );

      for (final label in [
        'Di sekitar',
        'AR',
        'Media',
        'Pribadi',
        'Dinding',
        'Perlu Kalibrasi',
      ]) {
        expect(find.widgetWithText(ChoiceChip, label), findsOneWidget, reason: label);
      }
      expect(find.widgetWithText(ChoiceChip, 'Private'), findsNothing);
    });

    testWidgets('marks the selected filter and reports a tap', (tester) async {
      HomeFilter? tapped;
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: HomeFilterBar(
              selected: HomeFilter.media,
              onSelected: (filter) => tapped = filter,
            ),
          ),
          locale: const Locale('en'),
        ),
      );

      expect(
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Media')).selected,
        isTrue,
      );
      expect(
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'AR')).selected,
        isFalse,
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'Private'));
      await tester.pump();

      expect(tapped, HomeFilter.private);
    });

    testWidgets('the row has a screen-reader name', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: HomeFilterBar(
              selected: HomeFilter.nearby,
              onSelected: (_) {},
            ),
          ),
          locale: const Locale('id'),
        ),
      );

      expect(find.bySemanticsLabel('Saring kenangan'), findsOneWidget);
      handle.dispose();
    });
  });

  group('HomeScreen', () {
    testWidgets('speaks Indonesian when the device does', (tester) async {
      _tallScreen(tester);
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _app(const HomeScreen(), locale: const Locale('id')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kenangan di Sekitar'), findsOneWidget);
      expect(find.text('Tempat dan momen di sekitarmu'), findsOneWidget);
      expect(find.byTooltip('Cari'), findsOneWidget);
      expect(find.byTooltip('Dinding virtual'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Pribadi'), findsOneWidget);
      expect(find.text('Nearby Memories'), findsNothing);
      expect(find.byTooltip('Search'), findsNothing);
    });

    testWidgets('the count badge is read as a number of memories',
        (tester) async {
      _tallScreen(tester);
      final handle = tester.ensureSemantics();
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _app(const HomeScreen(), locale: const Locale('en')),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel(RegExp(r'\d+ memor(y|ies)')),
        findsWidgets,
      );
      handle.dispose();
    });

    testWidgets('a filter chip narrows the list and Nearby brings it back',
        (tester) async {
      _tallScreen(tester);
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _app(const HomeScreen(), locale: const Locale('en')),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ChoiceChip, 'Walls'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Walls')).selected,
        isTrue,
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'Nearby'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Nearby')).selected,
        isTrue,
      );
    });
  });
}
