# AR placement accuracy

How well a frame sits where its owner stood, faces the way it was hung and
hangs at the right height, and how well other people see it in the same place.
This page lists where each number comes from, what is known to be weak, and the
order the fixes go in. Status as of 2026-12-21.

Nothing here has been measured on a device yet. The "Findings" are read from
the code; the "Device checks" (`ACC-*`, also in `AR_DEVICE_VALIDATION_V1.md`)
are how each one gets confirmed or corrected.

## Where each quantity comes from

| Quantity | Source at capture | Stored as | Used when viewing |
|---|---|---|---|
| Latitude / longitude | `geolocator` GPS fix | `AnchorMemory.latitude/longitude` | distance, bearing, on-site rule (~20 m), projection |
| Horizontal accuracy | `Position.accuracy` | `captureMetadata.gpsAccuracyMeters` | precision chip, readiness, "needs calibration" |
| Altitude | `Position.altitude` (GPS height) | `captureMetadata.altitudeMeters` | vertical placement of the frame |
| Heading | `flutter_compass` (magnetic) | `captureMetadata.headingDegrees` | which way the frame faces |
| Pitch / roll | accelerometer gravity vector | `captureMetadata.pitch/rollDegrees` | readiness only |
| Local pose | ARCore/ARKit session | `localPose` | fine placement relative to the capture spot |

## Findings

Ranked by how much they can move a frame.

1. **Demo coordinates can be published.** With no location permission, no GPS
   or location switched off, the capture screen keeps a built-in Bandung
   position (accuracy 3.2 m, "High precision", source text "GPS + compass +
   gyro") and nothing stops it being published. A person elsewhere would hang
   a frame in Bandung. *Open; needs a product decision, see slice D.*
2. **Heading is magnetic, not true north.** `flutter_compass` reports
   magnetic heading. The difference (declination) is small in Indonesia, in the
   order of a degree, and large elsewhere, but it is a *systematic* error that
   every capture shares, and AR engines that anchor geospatially expect true
   north. At 20 m a 1° error is 0.35 m; at 50 m it is 0.9 m. *Open, slice C.*
3. **Altitude is GPS height with no stated accuracy or datum.** GPS height is
   commonly several times worse than the horizontal fix (10 m and more is
   normal) and, depending on platform and version, is height above the
   ellipsoid rather than sea level. A frame placed from it can float or sink by
   metres. *Accuracy now recorded at capture (this change); the placement
   policy is open, slice E.*
4. **One GPS fix, taken after at most 2 s.** The first fix after opening the
   camera is often the worst one. *Fixed at capture in this change.*
5. **One compass sample after 300 ms.** A single reading can be a spike, and
   nothing said whether the compass was steady. *Fixed at capture in this
   change.*
6. **Pitch and roll from one accelerometer reading.** Hand tremor shows up
   directly. *Averaged over a few samples in this change.*
7. **The on-site rule ignores accuracy.** A person 15 m from a frame with a
   ±12 m fix is "on site" one second and "off site" the next. The viewer
   should compare distance with the combined uncertainty of the viewer's fix
   and the frame's stored accuracy. *Open, slice F.*
8. **Accuracy bands are coarse.** The chips use 3 m and 8 m only. *Fine for
   now; revisit with measured numbers from the device checks.*

## Error budget

Errors add in quadrature when they are independent. A frame captured with a
horizontal accuracy `a` and viewed with accuracy `b` can appear
`sqrt(a² + b²)` from where it was hung: two ±5 m fixes already allow about
7 m. Heading adds an error that grows with distance: `d · tan(θ)`.
Frame position can therefore only be as good as the weaker of the two fixes,
which is why the capture side waits for a good fix and why the viewer must not
promise better than it has.

Target for a frame hung outdoors in open sky, once the slices below are in:

- position: within 3 m at capture (the settle target) and an honest stored
  accuracy;
- heading: within 5° of true north, with a spread recorded;
- height: stored with its accuracy, not trusted when worse than 15 m.

## Slices

| Slice | What | Status |
|---|---|---|
| A | Capture settles: waits up to 3 s for the GPS to reach 3 m, averages only fixes that agree, keeps the best accuracy; samples the compass (circular mean, spike rejection, spread) and averages the accelerometer; records vertical accuracy and heading spread; "compass is swinging" guidance | this change |
| B | Persist and sync the new fields (`altitudeAccuracyMeters`, `headingSpreadDegrees`, heading reference) in `AnchorCaptureMetadata`, the sync payload, the memory backend and the AR diagnostics export | B1 (app: metadata, on-device store, local sync payload) done; B2 (memory service, frame upload) done; diagnostics export and heading reference remain |
| C | True north: apply magnetic declination (World Magnetic Model) at capture and when the viewer reads its own compass; store which reference a heading uses so old frames are not corrected twice | C1 done: offline WMM2025 calculator in `ar_engine` (`ARMagneticDeclinationModel`), not wired in. C2 (capture records reference + declination; blocked on ACC-08), C3 (viewer) remain |
| D | No demo coordinates in a published frame: block publish with a clear message when there is no device fix | done, see `AR_CAPTURE_LOCATION_GATE.md` |
| E | Altitude policy: place relative to the viewer's height instead of absolute GPS height unless vertical accuracy is good; show a hint when height is rough | E1 done (#378): `ARVerticalPlacementPolicy` in `ar_engine` and an opt-in `verticalPolicy` on `JejakuGeoProjector`. E2 done: the app uses it (see below). E3 done: the focused-frame panel says when a height is approximate or missing (below). Remaining for slice E: thresholds after device checks (slice G) |
| F | Viewer: on-site rule and frame confidence use the combined uncertainty; draw the uncertainty on the map and in the AR HUD | planned |
| G | Measured error numbers from the device protocol below replace the guessed thresholds | after devices |

### What slice A changes in behaviour

- Opening the capture preview now takes up to about 3 s for the GPS to settle
  (it stops as soon as a fix is within 3 m). Before, it took the first fix
  within 2 s.
- The reported accuracy is the best single fix's accuracy. It is never made
  smaller by averaging, because consecutive fixes share most of their error.
- A compass whose samples spread more than 8° puts the capture in "calibrate"
  readiness and says why.
- Slice A alone kept the new values in the capture snapshot only; slice B1
  (below) stores them.

### What slice B1 changes

- `AnchorCaptureMetadata` has nullable `altitudeAccuracyMeters` and
  `headingSpreadDegrees`, filled from the capture snapshot when a frame is
  published (publish form and AR "Publish now").
- The on-device store writes them only when known and reads them back as
  unknown when absent, negative, non-finite or not a number, so an old or
  damaged record never invents an accuracy.
- The local-first sync payload adds `location.altitudeAccuracyMeters` and
  `captureMetadata.headingSpreadDegrees` only when known, so the payload and
  fingerprint of frames without them do not change (no spurious re-sync).
- Frames saved before this change stay "unknown", never back-filled.

### What slice B2 changes

- The frame upload sends `altitudeAccuracyMeters` and `headingSpreadDegrees`
  with `POST /memories` when known (`FramePublishJob`, same limits as the
  service; a value outside them is left out instead of failing the frame).
- The memory service validates and stores them on the record (altitude
  accuracy 0.1 m - 10 km, compass spread 0 - 360 degrees; anything else is a
  400) and returns them in the `anchor` object. `PATCH .../anchor` that moves
  the position, or turns the heading, without a new value clears the old one.
  Old request shapes keep working (the fields are optional).
- The memory store is in memory today, so there is no schema to migrate.
- Still open: the AR diagnostics export does not list them, and the heading
  reference (magnetic vs true north) belongs to slice C.

### Honest accuracy on the publish form

The publish form used to let the person drag a "GPS accuracy" slider, and its
"Improve GPS" button set the accuracy to a fixed 6 m. Both wrote a number that
nothing measured, so the stored accuracy could be made up. Now:

- The slider is gone; the accuracy chip is read-only.
- "Improve GPS" re-reads the device location (up to about 3 s, with a message
  while it waits). The capture's coordinates and accuracy change only when the
  new fix is more accurate **and** no further away than the two accuracies added
  together (otherwise the person has walked off and the capture keeps the place
  it was taken). The altitude and its accuracy are replaced together, and only
  when the new fix reports its altitude accuracy.
- Each outcome has its own message: improved, no better fix yet, you have moved,
  could not read the GPS.
- `updateGpsAccuracy` stays only as a test seam (`@visibleForTesting`).

Device check **ACC-07**: with a weak fix (indoors), open the publish form, tap
"Improve GPS" at the window, then again near open sky. Expect "No better fix
yet" indoors and a real improvement outdoors; walk 30 m and expect "You have
moved". Not yet run on a device.

### What slice E1 adds

Frames are drawn at `frame height - viewer height`, both GPS heights. Each is
commonly off by 10 m or more, and two heights from different days or phones
differ by their combined error even when the frame is at the viewer's level, so
frames float or sink by metres. `ARVerticalPlacementPolicy` (`ar_engine`)
removes the part of the difference that is within one combined error
`sqrt(a² + b²)` and keeps the rest:

| Frame vs viewer (measured) | Both accuracies | Drawn at |
|---|---|---|
| +4 m | 1 m and 1 m (combined 1.4 m) | +2.6 m |
| +3 m | 5 m and 5 m (combined 7.1 m) | viewer's level |
| +10 m | not reported (assumed 10 m each, combined 14.1 m) | viewer's level |
| +40 m | not reported | +25.9 m (a real difference survives) |
| no height (missing, or 0.0 with no accuracy) | any | viewer's level |

The result also says how far to trust the height (`trusted` up to 3 m combined,
`rough` up to 10 m, `unreliable` above, or height unknown) for the hint in E3.
The assumed 10 m for an unreported accuracy, the 1-sigma dead zone and the 3 m
and 10 m bands are guesses until ACC-04 gives measured numbers (slice G).
`JejakuGeoProjector(verticalPolicy: ...)` applies it when projecting; without a
policy nothing changes. Not covered: frames placed from a stored local or
session pose (they do not use GPS height) and native geospatial (Earth) anchors,
which keep the stored absolute altitude.

### What slice E2 changes on screen

The viewer now places every frame that is positioned from GPS (not from a stored
local/session pose) with the policy above, in both the native 3D scene
(`ARMemorySceneSyncService`) and the 2D overlay (`projectAnchorMemories`, both
through `viewerGeoProjector` in `ar_memory_projection.dart`).

- The viewer's height accuracy comes from the live location fix
  (`Position.altitudeAccuracy`; 0 or not finite counts as not reported) and is
  kept on the capture preview snapshot. If a later fix reports no accuracy, the
  accuracy of the previous fix is kept (the snapshot does not clear values), so
  it can be slightly optimistic.
- Your own frames carry the accuracy recorded at capture (slice A). Other
  people's frames carry `anchor.altitudeAccuracyMeters` from the memory service
  (new field `RemoteFrame.altitudeAccuracyMeters`).
- Bug fixed: another person's frame without an altitude used to be mapped to
  0 m, so with a viewer at 700 m it was drawn 700 m below. A frame with no height
  (0.0 and no accuracy) is now treated as unknown and drawn at the viewer's level.
- Frames older than slice A have no accuracy: they are assumed 10 m, so a frame
  within about 14 m of height difference is drawn at the viewer's level, and
  one further off keeps the difference less about 14 m.
- Unchanged: frames placed from a stored local/session pose, native geospatial
  (Earth) anchors (only used when the viewer prefers them; the viewer currently
  does not), manual up corrections, the on-site distance rule (horizontal).

### What slice E3 shows

The panel for the frame the viewer is aiming at gets one extra line when the
frame's height is not trusted (`arVerticalPlacementHint`, English and
Indonesian):

- Rough or unreliable height: "Height is approximate (about ±N m)", N being
  the combined height error in whole metres (at least 1).
- No height at all (missing, or 0.0 with no accuracy): "This frame has no
  recorded height, so it is shown at your level."
- Trusted height (combined error up to 3 m): no line.

It is only on the focused frame, not on every frame in view: with phone GPS
heights most frames are not trusted today, so a mark on each would be noise.
`ARMemoryProjection.verticalPlacement` carries the evidence (null when the
projector has no vertical policy). The diagnostics sheet is not changed.

Device check ACC-09 (below) covers this slice.

## Device checks

Use a spot with a clear sky view and a known bearing (a straight wall or road
edge whose compass bearing you can read off a map).

- **ACC-01 GPS settle.** Cold-open the capture screen outdoors five times, noting
  the accuracy shown. Expect the reading to improve over the 3 s window and to
  settle at or under 8 m in open sky; record the median.
- **ACC-02 Repeatability.** Capture the same spot ten times without moving.
  Publish none. Record the spread of the ten positions. Expect the spread
  within about twice the reported accuracy.
- **ACC-03 Heading.** Stand facing along the known bearing and capture five
  times. Record each heading and the spread. Expect each within 10° of the map
  bearing before slice C, and the spread under 8°. Repeat next to a car or
  steel railing and expect the "compass is swinging" guidance.
- **ACC-04 Altitude.** Capture on the ground and on a floor above (known
  height difference). Compare. Expect an error of metres; this number sets the
  threshold in slice E.
- **ACC-08 Which north does the compass report.** On one Android and one iOS
  phone, in the same open spot, read the capture heading while facing a known
  *true* bearing from a map, and note the difference (where you are, the
  declination is shown by the diagnostics once slice C2 lands; until then use a
  published value for your city). The difference equals the declination if the
  platform reports magnetic north, and about zero if it reports true north.
  Repeat with location permission denied on iOS: a platform that switches
  between magnetic and true readings depending on location state is a hazard
  for slice C2. Nothing about heading correction is wired until this is known.
- **ACC-09 Vertical placement.** At a place with known floors or a slope, view
  a frame from the floor above, the same floor and the floor below, indoors and
  outdoors, on two phones. Record whether the drawn height is sensible and the
  `altitudeAccuracyMeters` each phone reports. This also feeds ACC-04 and the
  thresholds in slice G.
