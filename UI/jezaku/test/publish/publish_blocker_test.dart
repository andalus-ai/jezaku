import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/services/capture_metadata_service.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/publish/services/capture_publisher.dart';
import 'package:jejaku/features/publish/widgets/publish_location_needed_card.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

const _demo = CaptureSensorSnapshot(
  latitude: -6.9175,
  longitude: 107.6191,
  altitudeMeters: 714.2,
  headingDegrees: 245,
  pitchDegrees: -2,
  rollDegrees: 0.4,
  gpsAccuracyMeters: 3.2,
  anchorType: 'Hybrid geo/orientation',
  captureSource: 'GPS + compass + gyro',
);

void main() {
  group('CaptureSensorSnapshot.locationOrigin', () {
    test('defaults to demo so a snapshot is never real by accident', () {
      expect(_demo.locationOrigin, CaptureLocationOrigin.demo);
      expect(_demo.hasDeviceLocation, isFalse);
    });

    test('copyWith keeps the origin unless told otherwise', () {
      final device = _demo.copyWith(locationOrigin: CaptureLocationOrigin.device);

      expect(device.hasDeviceLocation, isTrue);
      expect(device.copyWith(gpsAccuracyMeters: 5).hasDeviceLocation, isTrue);
      expect(
        device.copyWith(locationOrigin: CaptureLocationOrigin.demo).hasDeviceLocation,
        isFalse,
      );
    });
  });

  group('CaptureMetadataService.previewSnapshot', () {
    test('is demo without a fix', () {
      final snapshot = const CaptureMetadataService().previewSnapshot();

      expect(snapshot.locationOrigin, CaptureLocationOrigin.demo);
    });

    test('is device when handed a fix', () {
      final snapshot = const CaptureMetadataService().previewSnapshot(
        location: const CaptureLocationFix(
          latitude: 1.5,
          longitude: 103.7,
          altitudeMeters: 20,
          gpsAccuracyMeters: 4,
        ),
      );

      expect(snapshot.locationOrigin, CaptureLocationOrigin.device);
      expect(snapshot.latitude, 1.5);
    });
  });

  group('captureSessionProvider.updatePreviewPose', () {
    ProviderContainer container() {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      return c;
    }

    test('starts as demo', () {
      final c = container();

      expect(c.read(captureSessionProvider).previewSnapshot.hasDeviceLocation,
          isFalse);
    });

    test('a live position makes it a device location', () {
      final c = container();

      c.read(captureSessionProvider.notifier).updatePreviewPose(
            latitude: 1.5,
            longitude: 103.7,
          );

      expect(c.read(captureSessionProvider).previewSnapshot.hasDeviceLocation,
          isTrue);
    });

    test('a heading-only update does not', () {
      final c = container();

      c.read(captureSessionProvider.notifier).updatePreviewPose(
            headingDegrees: 90,
          );

      expect(c.read(captureSessionProvider).previewSnapshot.hasDeviceLocation,
          isFalse);
    });

    test('a heading update after a position keeps it real', () {
      final c = container();
      final notifier = c.read(captureSessionProvider.notifier);

      notifier.updatePreviewPose(latitude: 1.5, longitude: 103.7);
      notifier.updatePreviewPose(headingDegrees: 90);

      expect(c.read(captureSessionProvider).previewSnapshot.hasDeviceLocation,
          isTrue);
    });
  });

  group('publishBlockerFor', () {
    test('blocks sample coordinates when a device location is required', () {
      expect(
        publishBlockerFor(snapshot: _demo, requireDeviceLocation: true),
        PublishBlocker.noDeviceLocation,
      );
    });

    test('allows a device location', () {
      expect(
        publishBlockerFor(
          snapshot:
              _demo.copyWith(locationOrigin: CaptureLocationOrigin.device),
          requireDeviceLocation: true,
        ),
        isNull,
      );
    });

    test('allows sample coordinates when the build opts out', () {
      expect(
        publishBlockerFor(snapshot: _demo, requireDeviceLocation: false),
        isNull,
      );
    });
  });

  group('publishCapturedMemory', () {
    Future<(AnchorMemory?, Object?)> publish(
      WidgetTester tester, {
      required bool required,
      required bool deviceLocation,
    }) async {
      AnchorMemory? memory;
      Object? error;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            requireDeviceLocationToPublishProvider.overrideWithValue(required),
          ],
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) {
                return TextButton(
                  onPressed: () {
                    final notifier =
                        ref.read(captureSessionProvider.notifier);
                    if (deviceLocation) {
                      notifier.updatePreviewPose(
                        latitude: 1.5,
                        longitude: 103.7,
                      );
                    }
                    notifier.stageCurrentCapture(capturedAt: DateTime(2026));
                    try {
                      memory = publishCapturedMemory(
                        ref,
                        CapturePublishOptions.defaults(ref),
                      );
                    } on Object catch (e) {
                      error = e;
                    }
                  },
                  child: const Text('go'),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      return (memory, error);
    }

    testWidgets('refuses a demo capture when a device location is required',
        (tester) async {
      final (memory, error) =
          await publish(tester, required: true, deviceLocation: false);

      expect(memory, isNull);
      expect(error, isA<PublishBlockedException>());
    });

    testWidgets('publishes a real location when it is required',
        (tester) async {
      final (memory, error) =
          await publish(tester, required: true, deviceLocation: true);

      expect(error, isNull);
      expect(memory, isNotNull);
      expect(memory!.latitude, 1.5);
    });

    testWidgets('publishes a demo capture when the build opts out',
        (tester) async {
      final (memory, error) =
          await publish(tester, required: false, deviceLocation: false);

      expect(error, isNull);
      expect(memory, isNotNull);
    });
  });

  group('PublishLocationNeededCard', () {
    Widget app(String language) => MaterialApp(
          locale: Locale(language),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: appSupportedLocales,
          home: const Scaffold(body: PublishLocationNeededCard()),
        );

    testWidgets('explains the problem in English', (tester) async {
      await tester.pumpWidget(app('en'));

      expect(find.text('Location needed'), findsOneWidget);
      expect(find.textContaining('retake the capture'), findsOneWidget);
    });

    testWidgets('explains the problem in Indonesian', (tester) async {
      await tester.pumpWidget(app('id'));

      expect(find.text('Lokasi diperlukan'), findsOneWidget);
      expect(find.textContaining('ambil ulang'), findsOneWidget);
    });
  });
}
