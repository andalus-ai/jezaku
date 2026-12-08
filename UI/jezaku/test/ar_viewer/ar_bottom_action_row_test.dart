import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_bottom_action_row.dart';
import 'package:material_ui/material_ui.dart';

Widget _row({
  bool busy = false,
  VoidCallback? onList,
  VoidCallback? onCapture,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: ARBottomActionRow(
          isCaptureBusy: busy,
          onList: onList ?? () {},
          onCapture: onCapture ?? () {},
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('offers List and Capture', (tester) async {
    await tester.pumpWidget(_row());

    expect(find.text('List'), findsOneWidget);
    expect(find.text('Capture'), findsOneWidget);
    expect(find.byIcon(Icons.list), findsOneWidget);
    expect(find.byIcon(Icons.add_a_photo), findsOneWidget);
  });

  testWidgets('each button calls its own action', (tester) async {
    var lists = 0;
    var captures = 0;
    await tester.pumpWidget(
      _row(onList: () => lists++, onCapture: () => captures++),
    );

    await tester.tap(find.text('List'));
    await tester.tap(find.byKey(const ValueKey('ar_viewer_capture_button')));

    expect(lists, 1);
    expect(captures, 1);
  });

  testWidgets('capture is disabled while a capture is in progress', (
    tester,
  ) async {
    var captures = 0;
    await tester.pumpWidget(_row(busy: true, onCapture: () => captures++));

    final capture = tester.widget<ButtonStyleButton>(
      find.byKey(const ValueKey('ar_viewer_capture_button')),
    );
    expect(capture.onPressed, isNull);

    await tester.tap(
      find.byKey(const ValueKey('ar_viewer_capture_button')),
      warnIfMissed: false,
    );
    expect(captures, 0);
  });

  testWidgets('List still works while a capture is in progress', (
    tester,
  ) async {
    var lists = 0;
    await tester.pumpWidget(_row(busy: true, onList: () => lists++));

    await tester.tap(find.text('List'));

    expect(lists, 1);
  });
}
