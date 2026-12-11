import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/parent/models/child_account.dart';
import 'package:jejaku/features/parent/presentation/parent_dashboard_presentation.dart';
import 'package:jejaku/features/parent/states/parent_providers.dart';
import 'package:jejaku/features/parent/widgets/add_child_dialog.dart';
import 'package:jejaku/features/parent/widgets/add_geofence_dialog.dart';
import 'package:jejaku/features/parent/widgets/child_screen_time_card.dart';
import 'package:jejaku/features/parent/widgets/extension_request_dialog.dart';

/// Opens [open] from a button and records what the dialog resolved to.
Future<void> _pumpHost<T>(
  WidgetTester tester, {
  required Future<T> Function(BuildContext context) open,
  required void Function(T result) onResult,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async => onResult(await open(context)),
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

ChildAccount _sampleChild() {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  return container.read(childAccountsProvider).first;
}

void main() {
  group('add child dialog', () {
    testWidgets('shows the default age and blocks an empty name',
        (tester) async {
      ChildDraft? result;
      var resolved = false;
      await _pumpHost<ChildDraft?>(
        tester,
        open: showAddChildDialog,
        onResult: (draft) {
          result = draft;
          resolved = true;
        },
      );

      final ageField = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const ValueKey('child_age_field')),
          matching: find.byType(TextField),
        ),
      );
      expect(ageField.controller?.text, '$defaultChildAge');

      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();

      expect(find.text('Name required'), findsOneWidget);
      expect(find.text('Add child'), findsOneWidget);
      expect(resolved, isFalse);

      await tester.enterText(
        find.byKey(const ValueKey('child_name_field')),
        'Zia',
      );
      await tester.pump();
      expect(find.text('Name required'), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey('child_age_field')),
        '9',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();

      expect(result?.name, 'Zia');
      expect(result?.age, 9);
    });

    testWidgets('cancel resolves to null', (tester) async {
      ChildDraft? result = const ChildDraft(name: 'unset', age: 0);
      await _pumpHost<ChildDraft?>(
        tester,
        open: showAddChildDialog,
        onResult: (draft) => result = draft,
      );

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(result, isNull);
    });
  });

  group('add geofence dialog', () {
    testWidgets('defaults to a safe zone of the default radius',
        (tester) async {
      GeofenceDraft? result;
      await _pumpHost<GeofenceDraft?>(
        tester,
        open: showAddGeofenceDialog,
        onResult: (draft) => result = draft,
      );

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Name required'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('geofence_name_field')),
        'Library',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(result?.name, 'Library');
      expect(result?.radiusMeters, defaultGeofenceRadiusMeters);
      expect(result?.type, GeoFenceType.safe);
    });

    testWidgets('lets the parent choose an alert zone', (tester) async {
      GeofenceDraft? result;
      await _pumpHost<GeofenceDraft?>(
        tester,
        open: showAddGeofenceDialog,
        onResult: (draft) => result = draft,
      );

      await tester.enterText(
        find.byKey(const ValueKey('geofence_name_field')),
        'Main road',
      );
      await tester.enterText(
        find.byKey(const ValueKey('geofence_radius_field')),
        '60',
      );
      await tester.tap(find.byType(DropdownButtonFormField<GeoFenceType>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alert zone').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(result?.name, 'Main road');
      expect(result?.radiusMeters, 60);
      expect(result?.type, GeoFenceType.alert);
    });
  });

  group('extension request dialog', () {
    testWidgets('asks about the child and resolves to the decision',
        (tester) async {
      final child = _sampleChild().copyWith(name: 'Anna');
      ExtensionDecision? result;
      await _pumpHost<ExtensionDecision?>(
        tester,
        open: (context) => showExtensionRequestDialog(context, child),
        onResult: (decision) => result = decision,
      );

      expect(
        find.text('Anna is asking for 15 more minutes today.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Approve 15 min'));
      await tester.pumpAndSettle();
      expect(result, ExtensionDecision.approve);
    });

    testWidgets('deny resolves to deny', (tester) async {
      final child = _sampleChild();
      ExtensionDecision? result;
      await _pumpHost<ExtensionDecision?>(
        tester,
        open: (context) => showExtensionRequestDialog(context, child),
        onResult: (decision) => result = decision,
      );

      await tester.tap(find.text('Deny'));
      await tester.pumpAndSettle();
      expect(result, ExtensionDecision.deny);
    });

    testWidgets('dismissing without a choice resolves to null', (tester) async {
      final child = _sampleChild();
      ExtensionDecision? result = ExtensionDecision.approve;
      await _pumpHost<ExtensionDecision?>(
        tester,
        open: (context) => showExtensionRequestDialog(context, child),
        onResult: (decision) => result = decision,
      );

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      expect(result, isNull);
    });
  });

  group('screen time card', () {
    testWidgets('names the progress bar for screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChildScreenTimeCard(
              child: _sampleChild(),
              onReviewExtension: () {},
            ),
          ),
        ),
      );

      expect(
        find.bySemanticsLabel(RegExp('Screen time used today')),
        findsWidgets,
      );
      handle.dispose();
    });

    testWidgets('offers the review button only for a pending request',
        (tester) async {
      final child = _sampleChild();
      var reviews = 0;

      Future<void> pumpCard(ChildAccount account) {
        return tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ChildScreenTimeCard(
                child: account,
                onReviewExtension: () => reviews++,
              ),
            ),
          ),
        );
      }

      await pumpCard(child.copyWith(hasPendingExtension: false));
      expect(find.text('Review Extension Request'), findsNothing);

      await pumpCard(child.copyWith(hasPendingExtension: true));
      await tester.tap(find.text('Review Extension Request'));
      expect(reviews, 1);
    });
  });
}
