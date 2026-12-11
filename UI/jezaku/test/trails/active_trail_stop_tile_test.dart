import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/features/trails/presentation/active_trail_route_presentation.dart';
import 'package:jejaku/features/trails/widgets/active_trail_route_tiles.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const point = ARTrailRoutePoint(
    memoryId: 'anchor_gate',
    title: 'Old gate',
    latitude: -6.9,
    longitude: 107.6,
  );

  Future<void> pumpTile(
    WidgetTester tester, {
    VoidCallback? onTap,
    VoidCallback? onOpenDetails,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ActiveTrailRouteStopTile(
            point: point,
            stopNumber: 1,
            status: ActiveTrailStopStatus.upcoming,
            onTap: onTap ?? () {},
            onOpenDetails: onOpenDetails ?? () {},
          ),
        ),
      ),
    );
  }

  testWidgets('the stop-details button keeps a 48 dp touch target', (
    tester,
  ) async {
    await pumpTile(tester);

    final size = tester.getSize(
      find.byKey(const ValueKey('active_trail_route_stop_details_anchor_gate')),
    );

    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  });

  testWidgets('tapping the details button opens details, not the stop', (
    tester,
  ) async {
    var taps = 0;
    var detailsOpened = 0;
    await pumpTile(
      tester,
      onTap: () => taps++,
      onOpenDetails: () => detailsOpened++,
    );

    await tester.tap(
      find.byKey(const ValueKey('active_trail_route_stop_details_anchor_gate')),
    );

    expect(detailsOpened, 1);
    expect(taps, 0);
  });
}
