import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/virtual_wall/states/wall_providers.dart';
import 'package:jejaku/features/virtual_wall/widgets/empty_wall_filter_state.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzEmptyState;
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, Widget child) {
  return tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
}

void main() {
  group('EmptyWallFilterState', () {
    testWidgets('names the active filter when there is no search query', (
      tester,
    ) async {
      await _pump(
        tester,
        const EmptyWallFilterState(filter: ARWallFilter.nearby, query: ''),
      );

      expect(find.byType(JzEmptyState), findsOneWidget);
      expect(find.text('No nearby walls'), findsOneWidget);
      expect(
        find.text('Create or join a wall to see it in this view.'),
        findsOneWidget,
      );
    });

    testWidgets('reports a failed search instead of the filter name', (
      tester,
    ) async {
      await _pump(
        tester,
        const EmptyWallFilterState(filter: ARWallFilter.group, query: 'cafe'),
      );

      expect(find.text('No matching walls'), findsOneWidget);
      expect(find.text('No group walls'), findsNothing);
    });

    testWidgets('stays readable at large text scale', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: const Scaffold(
              body: EmptyWallFilterState(
                filter: ARWallFilter.public,
                query: '',
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('No public walls'), findsOneWidget);
    });
  });
}
