import 'package:flutter_test/flutter_test.dart';
import 'package:jezaku_admin/models/admin_section.dart';
import 'package:jezaku_admin/widgets/admin_section_search_delegate.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('adminSections', () {
    test('lists the management areas with Overview first', () {
      expect(adminSections, hasLength(10));
      expect(adminSections.first.label, 'Overview');
    });

    test('labels are unique and every section has a description', () {
      final labels = adminSections.map((s) => s.label).toList();
      expect(labels.toSet(), hasLength(labels.length));
      for (final section in adminSections) {
        expect(section.description, isNotEmpty, reason: section.label);
      }
    });
  });

  group('AdminSection.matches', () {
    const section = AdminSection(
      'Trust & Safety',
      Icons.shield_outlined,
      'Reports, moderation and restrictions',
    );

    test('matches the label, ignoring case', () {
      expect(section.matches('trust'), isTrue);
      expect(section.matches('SAFETY'), isTrue);
    });

    test('matches the description', () {
      expect(section.matches('moderation'), isTrue);
    });

    test('an empty query matches', () {
      expect(section.matches(''), isTrue);
    });

    test('does not match unrelated text', () {
      expect(section.matches('commerce'), isFalse);
    });
  });

  group('AdminSection.matchingIndexes', () {
    test('returns indexes in order', () {
      final indexes = AdminSection.matchingIndexes(adminSections, 'and');
      expect(indexes, isNotEmpty);
      expect(indexes, orderedEquals([...indexes]..sort()));
      for (final i in indexes) {
        expect(adminSections[i].matches('and'), isTrue);
      }
    });

    test('an empty query returns every index', () {
      expect(
        AdminSection.matchingIndexes(adminSections, ''),
        List.generate(adminSections.length, (i) => i),
      );
    });

    test('no match returns nothing', () {
      expect(AdminSection.matchingIndexes(adminSections, 'zzzzzz'), isEmpty);
    });
  });

  group('AdminSectionSearchDelegate', () {
    Future<void> openSearch(
      WidgetTester tester, {
      required ValueChanged<int> onSelected,
      required ValueChanged<AdminSection?> onClosed,
    }) async {
      // Tall enough that the lazy list builds every area, not just the first.
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    final result = await showSearch<AdminSection?>(
                      context: context,
                      delegate:
                          AdminSectionSearchDelegate(onSelected: onSelected),
                    );
                    onClosed(result);
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows every area before typing', (tester) async {
      await openSearch(tester, onSelected: (_) {}, onClosed: (_) {});

      expect(find.text('Search management areas'), findsOneWidget);
      for (final section in adminSections) {
        expect(find.text(section.label), findsOneWidget, reason: section.label);
      }
    });

    testWidgets('filters by what is typed', (tester) async {
      await openSearch(tester, onSelected: (_) {}, onClosed: (_) {});

      await tester.enterText(find.byType(TextField), 'audit');
      await tester.pumpAndSettle();

      expect(find.text('Audit'), findsOneWidget);
      expect(find.text('Commerce'), findsNothing);
    });

    testWidgets('says so when nothing matches', (tester) async {
      await openSearch(tester, onSelected: (_) {}, onClosed: (_) {});

      await tester.enterText(find.byType(TextField), 'zzzzzz');
      await tester.pumpAndSettle();

      expect(find.text('No matching management areas'), findsOneWidget);
    });

    testWidgets('choosing a result reports its index and closes',
        (tester) async {
      int? selected;
      AdminSection? closedWith;
      var closed = false;
      await openSearch(
        tester,
        onSelected: (index) => selected = index,
        onClosed: (section) {
          closed = true;
          closedWith = section;
        },
      );

      await tester.tap(find.text('Audit'));
      await tester.pumpAndSettle();

      final auditIndex =
          adminSections.indexWhere((section) => section.label == 'Audit');
      expect(selected, auditIndex);
      expect(closed, isTrue);
      expect(closedWith?.label, 'Audit');
      expect(find.text('Search management areas'), findsNothing);
    });

    testWidgets('the back button closes without a selection', (tester) async {
      int? selected;
      var closed = false;
      AdminSection? closedWith;
      await openSearch(
        tester,
        onSelected: (index) => selected = index,
        onClosed: (section) {
          closed = true;
          closedWith = section;
        },
      );

      await tester.tap(find.byTooltip('Close search'));
      await tester.pumpAndSettle();

      expect(selected, isNull);
      expect(closed, isTrue);
      expect(closedWith, isNull);
    });

    testWidgets('clear empties the query', (tester) async {
      await openSearch(tester, onSelected: (_) {}, onClosed: (_) {});
      await tester.enterText(find.byType(TextField), 'zzzzzz');
      await tester.pumpAndSettle();
      expect(find.text('No matching management areas'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();

      expect(find.text('Audit'), findsOneWidget);
    });
  });
}
