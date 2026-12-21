# Publishing needs a real device location

Slice D of the AR placement accuracy series (see `AR_PLACEMENT_ACCURACY.md`
once #352 lands).

## Problem

Before a device fix arrives, a capture carries built-in sample coordinates
(Bandung, `-6.9175, 107.6191`, altitude 714.2 m, "+/- 3.2 m", "High precision",
source "GPS + compass + gyro"). Nothing stopped a person from publishing that
capture, so a frame could be pinned to a place they were never at, with
metadata that claimed a high-precision GPS lock. The imported-photo
candidates in `capture_import_service.dart` are also sample data.

## Behaviour

* `CaptureSensorSnapshot.locationOrigin` is `device` or `demo`. It **defaults
  to `demo`** (fail closed): a snapshot only counts as real when something says
  a device produced it.
  * `CaptureMetadataService.previewSnapshot` is `device` only when handed a
    fix.
  * `refreshPreviewFromDeviceSensors` marks the snapshot `device` only when the
    sensor read really returned a location; a failed read keeps the previous
    origin.
  * `updatePreviewPose` marks it `device` when it carries both latitude and
    longitude (a live AR location update). Heading-only updates leave it alone.
  * Imported sample candidates stay `demo`.
* `publishBlockerFor` returns `PublishBlocker.noDeviceLocation` for a demo
  snapshot when `requireDeviceLocationToPublishProvider` is on.
  `publishCapturedMemory` throws `PublishBlockedException` as a last-resort
  guard.
* Publish form: a banner ("Location needed") explains what to do, and the
  primary button is disabled and relabelled "Location needed".
* AR viewer "Publish now": when blocked it opens the publish form instead of
  publishing, so the capture is never silently dropped and the banner explains
  why.

## Development override

`requireDeviceLocationToPublishProvider` defaults to `false` (so unit tests and
fixtures can publish), and `main.dart` turns it **on for every build** unless
it is started with `--dart-define=JEZAKU_ALLOW_DEMO_LOCATION=true`. Use the
define for emulators without a location; never for release builds.

## Not fixed here (found while doing this slice)

The publish form's "Improve GPS" action
(`improvedGpsAccuracyMeters = 6.0` in `publish_presentation.dart`) and the
editable GPS-accuracy slider simply overwrite the stored accuracy value. They
do not improve or re-measure anything, so the recorded accuracy can be made up
by the person or by the button. Handle in a later slice (re-read the device fix
instead of writing a number, and make the slider read-only).

## Device check

| ID | Check | Expected |
| --- | --- | --- |
| ACC-05 | Deny the location permission (or use airplane mode in a basement), open the AR viewer, take a snapshot and choose "Publish now". | The publish form opens with the "Location needed" banner and a disabled button; nothing is published. |
| ACC-06 | Grant location, wait for a fix, repeat. | "Publish now" publishes where you stand; the stored coordinates are your real position, not Bandung. |

Not yet run on a device.
