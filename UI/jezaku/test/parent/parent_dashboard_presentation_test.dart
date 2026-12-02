import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/parent/models/child_account.dart';
import 'package:jejaku/features/parent/presentation/parent_dashboard_presentation.dart';
import 'package:jejaku/features/parent/states/parent_providers.dart';

ChildAccount _sampleChild() {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  return container.read(childAccountsProvider).first;
}

void main() {
  group('buildChildDraft', () {
    test('requires a name and trims it', () {
      expect(buildChildDraft(name: '', ageText: '9'), isNull);
      expect(buildChildDraft(name: '   ', ageText: '9'), isNull);

      final draft = buildChildDraft(name: '  Zia  ', ageText: ' 9 ');
      expect(draft?.name, 'Zia');
      expect(draft?.age, 9);
    });

    test('falls back to the default age when the age is not a number', () {
      expect(buildChildDraft(name: 'Zia', ageText: '')?.age, defaultChildAge);
      expect(buildChildDraft(name: 'Zia', ageText: 'nine')?.age,
          defaultChildAge);
      expect(buildChildDraft(name: 'Zia', ageText: '9.5')?.age,
          defaultChildAge);
    });

    test('leaves out-of-range ages to the controller', () {
      expect(buildChildDraft(name: 'Zia', ageText: '40')?.age, 40);
    });
  });

  group('buildGeofenceDraft', () {
    test('requires a name and keeps the chosen type', () {
      expect(
        buildGeofenceDraft(
          name: ' ',
          radiusText: '180',
          type: GeoFenceType.safe,
        ),
        isNull,
      );

      final draft = buildGeofenceDraft(
        name: ' Library ',
        radiusText: ' 180 ',
        type: GeoFenceType.alert,
      );
      expect(draft?.name, 'Library');
      expect(draft?.radiusMeters, 180);
      expect(draft?.type, GeoFenceType.alert);
    });

    test('falls back to the default radius when it is not a number', () {
      final draft = buildGeofenceDraft(
        name: 'Library',
        radiusText: 'far',
        type: GeoFenceType.safe,
      );
      expect(draft?.radiusMeters, defaultGeofenceRadiusMeters);
    });
  });

  group('formatDuration', () {
    test('shows minutes below an hour', () {
      expect(formatDuration(Duration.zero), '0m');
      expect(formatDuration(const Duration(minutes: 37)), '37m');
      expect(formatDuration(const Duration(minutes: 59)), '59m');
    });

    test('shows hours and remaining minutes from an hour up', () {
      expect(formatDuration(const Duration(hours: 1)), '1h 0m');
      expect(formatDuration(const Duration(minutes: 125)), '2h 5m');
    });
  });

  group('screen time', () {
    test('progress is the used share of the limit, clamped to 0..1', () {
      expect(
        screenTimeProgress(
          used: const Duration(minutes: 30),
          limit: const Duration(minutes: 60),
        ),
        0.5,
      );
      expect(
        screenTimeProgress(
          used: const Duration(minutes: 90),
          limit: const Duration(minutes: 60),
        ),
        1,
      );
      expect(
        screenTimeProgress(used: Duration.zero, limit: const Duration(hours: 1)),
        0,
      );
    });

    test('a missing limit counts as nothing used', () {
      expect(
        screenTimeProgress(
          used: const Duration(minutes: 30),
          limit: Duration.zero,
        ),
        0,
      );
    });

    test('label shows minutes used and allowed', () {
      expect(
        screenTimeLabel(
          used: const Duration(minutes: 37),
          limit: const Duration(minutes: 45),
        ),
        '37m / 45m',
      );
    });
  });

  group('child labels', () {
    test('initial is the first character, with a placeholder for no name', () {
      expect(childInitial('Anna'), 'A');
      expect(childInitial('😀 Zia'), '😀');
      expect(childInitial(''), '?');
    });

    test('presence label distinguishes online from last active', () {
      final child = _sampleChild();

      expect(
        childPresenceLabel(child.copyWith(isOnline: true)),
        'Online now',
      );
      expect(
        childPresenceLabel(
          child.copyWith(isOnline: false, lastActiveLabel: '5 min ago'),
        ),
        'Last active 5 min ago',
      );
    });
  });

  group('geofence labels', () {
    test('type and radius', () {
      expect(geofenceTypeLabel(GeoFenceType.safe), 'Safe zone');
      expect(geofenceTypeLabel(GeoFenceType.alert), 'Alert zone');
      expect(
        geofenceRadiusLabel(
          const GeoFence(
            id: 'g1',
            name: 'Library',
            radiusMeters: 180,
            type: GeoFenceType.safe,
          ),
        ),
        '180 m radius',
      );
    });
  });

  group('messages', () {
    test('name the child or the thing that was added', () {
      final child = _sampleChild().copyWith(name: 'Anna');

      expect(
        extensionRequestMessage(child),
        'Anna is asking for 15 more minutes today.',
      );
      expect(extensionDeniedMessage(child), 'Anna extension denied.');
      expect(extensionApprovedMessage(child), 'Anna extension approved.');
      expect(
        childProfileAddedMessage(const ChildDraft(name: 'Zia', age: 9)),
        'Zia child profile added.',
      );
      expect(
        geofenceAddedMessage(
          const GeofenceDraft(
            name: 'Library',
            radiusMeters: 180,
            type: GeoFenceType.safe,
          ),
        ),
        'Library geofence added.',
      );
    });
  });
}
