import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/parent/models/child_account.dart';
import 'package:jejaku/features/parent/screens/child_safety_dashboard_screen.dart';
import 'package:jejaku/features/parent/states/parent_providers.dart';
import 'package:jejaku/features/parent/widgets/child_restriction_card.dart';
import 'package:material_ui/material_ui.dart';

bool _switchValue(WidgetTester tester, ChildRestriction restriction) {
  return tester
      .widget<SwitchListTile>(
        find.byKey(ChildRestrictionCard.switchKey(restriction)),
      )
      .value;
}

void main() {
  group('ChildRestrictionCard', () {
    testWidgets('shows each switch as the restrictions say', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ChildRestrictionCard(
                restrictions: ChildSafetyRestrictions.teen(),
                onChanged: (_, __) {},
              ),
            ),
          ),
        ),
      );

      expect(_switchValue(tester, ChildRestriction.blockInappropriate), isTrue);
      expect(_switchValue(tester, ChildRestriction.blockStrangers), isFalse);
      expect(
        _switchValue(tester, ChildRestriction.requireFriendApproval),
        isTrue,
      );
      expect(
        _switchValue(tester, ChildRestriction.hidePreciseLocation),
        isFalse,
      );
      expect(find.text('Block unknown people'), findsOneWidget);
    });

    testWidgets('reports which switch changed and to what', (tester) async {
      final changes = <(ChildRestriction, bool)>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ChildRestrictionCard(
                restrictions: ChildSafetyRestrictions.teen(),
                onChanged: (restriction, enabled) =>
                    changes.add((restriction, enabled)),
              ),
            ),
          ),
        ),
      );

      await tester.tap(
        find.byKey(
          ChildRestrictionCard.switchKey(ChildRestriction.blockStrangers),
        ),
      );
      await tester.pump();

      expect(changes, [(ChildRestriction.blockStrangers, true)]);
      // Stateless: without a new value from the parent the switch stays put.
      expect(_switchValue(tester, ChildRestriction.blockStrangers), isFalse);
    });
  });

  group('ChildSafetyDashboardScreen restriction switches', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
      addTearDown(container.dispose);
    });

    Future<void> pumpScreen(WidgetTester tester, String childId) async {
      tester.view.physicalSize = const Size(800, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: ChildSafetyDashboardScreen(childId: childId)),
        ),
      );
    }

    testWidgets('a switch writes through to the stored child', (tester) async {
      await pumpScreen(tester, 'anna');
      expect(_switchValue(tester, ChildRestriction.blockStrangers), isTrue);

      await tester.tap(
        find.byKey(
          ChildRestrictionCard.switchKey(ChildRestriction.blockStrangers),
        ),
      );
      await tester.pump();

      final anna = container
          .read(childAccountsProvider)
          .singleWhere((child) => child.id == 'anna');
      expect(anna.restrictions.blockStrangers, isFalse);
      expect(_switchValue(tester, ChildRestriction.blockStrangers), isFalse);
    });

    testWidgets('a change is still there when the screen is opened again',
        (tester) async {
      await pumpScreen(tester, 'anna');
      await tester.tap(
        find.byKey(
          ChildRestrictionCard.switchKey(ChildRestriction.hidePreciseLocation),
        ),
      );
      await tester.pump();

      // Leave and come back: a fresh screen instance for the same child.
      await tester.pumpWidget(const SizedBox());
      await pumpScreen(tester, 'anna');

      expect(
        _switchValue(tester, ChildRestriction.hidePreciseLocation),
        isFalse,
      );
    });

    testWidgets('another change to the child shows on the open screen',
        (tester) async {
      await pumpScreen(tester, 'james');
      expect(_switchValue(tester, ChildRestriction.blockStrangers), isFalse);

      container.read(childAccountsProvider.notifier).setRestriction(
            childId: 'james',
            restriction: ChildRestriction.blockStrangers,
            enabled: true,
          );
      await tester.pump();

      expect(_switchValue(tester, ChildRestriction.blockStrangers), isTrue);
    });

    testWidgets('an unknown child shows the not-found message', (tester) async {
      await pumpScreen(tester, 'nobody');

      expect(find.text('Child account not found'), findsOneWidget);
    });
  });
}
