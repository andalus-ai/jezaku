# AR Device Validation v1 (Android-first)

## Purpose

This runbook defines the first repeatable, physical-device validation pass for Jezaku's AR experience. It complements the existing `ar_engine_testkit` integration tests; it does not replace them.

The first goal is to establish whether the current Flutter-to-native AR path behaves reliably on real Android hardware before expanding the SLAM roadmap.

## Scope

In scope:

- Android camera permission and session lifecycle.
- Native AR capability/configuration resolution.
- Camera preview and first-frame readiness.
- Horizontal/vertical plane detection where supported.
- Anchor placement, tracking, and session teardown.
- App background/foreground behavior.
- Runtime diagnostics export and reproducible defect reports.

Out of scope for this pass:

- Claiming cross-session world-map persistence unless the active native provider explicitly supports it.
- Claiming shared/cross-device anchors.
- Benchmarking production SLAM accuracy from synthetic fixtures.
- Enabling unsupported ARCore capabilities through UI flags.

## 1. Build and test baseline

Run from the repository root:

```bash
cd UI/jezaku
flutter pub get
flutter analyze
flutter test
flutter test integration_test/ar_engine_integration_test.dart
```

Record the Flutter version, Dart version, Android SDK version, device model, Android version, and app commit SHA with the test results.

The integration test currently uses `ArEngineTestHarness`. A passing result verifies the public integration contract against the test platform; it is not evidence that a physical device's camera, sensors, or ARCore runtime works.

## 2. Physical-device prerequisites

- A physical Android device; do not use an emulator as the acceptance device.
- Google Play Services for AR / ARCore installed and updated when required by the device.
- Camera permission granted.
- Location permission granted only for geospatial scenarios.
- Device date/time set automatically.
- Adequate lighting and a textured environment for tracking tests.
- Battery above 30%; remove thermal/battery saver constraints for baseline runs.
- Network available for capability/service checks, then repeat offline-capable scenarios with network disabled.

Test at least one mid-range supported Android device first. Add a higher-end device as a comparison, not as the only acceptance device.

## 3. Test protocol

For each test, capture the device model, app SHA, result, elapsed time, and exported AR diagnostics bundle when available.

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| AND-AR-01 | Permission denied | Deny camera permission, open AR viewer, then retry after granting permission in system settings. | Clear permission state; no crash; retry starts a fresh session. |
| AND-AR-02 | Cold start | Force-stop app, launch, open AR viewer. Repeat five times. | Camera/session initializes without crash in all five attempts; startup timing recorded. |
| AND-AR-03 | First frame | Open viewer in a well-lit textured room. | Camera preview appears and runtime health stops reporting missing/stale frames. |
| AND-AR-04 | Plane detection | Slowly scan floor and a wall for 20 seconds. | Supported plane types become visible/reported; unsupported capabilities are reported honestly. |
| AND-AR-05 | Anchor placement | Place one test object on a detected horizontal plane. Walk around it slowly. | Object remains attached to the selected anchor during the same session; no unexplained jump. |
| AND-AR-06 | Tracking interruption | Cover the camera for 3–5 seconds, uncover it, and scan the environment. | Tracking state changes are visible; recovery or explicit relocalization-required state is reported; no false success. |
| AND-AR-07 | Background/foreground | Send app to background for 10 seconds, return to viewer. | No stale native controller is reused; session resumes or is recreated with a visible state transition. |
| AND-AR-08 | Repeated lifecycle | Enter/exit AR viewer ten times. | No crash, duplicate camera ownership, or steadily increasing resource usage. |
| AND-AR-09 | Permission revoked | Revoke camera permission while app is stopped, then reopen. | Permission is rechecked; app gives a recoverable explanation. |
| AND-AR-10 | Network loss | Start viewer, disable network, continue local plane/anchor interaction. | Local AR remains usable where native provider permits; network-dependent features show a clear degraded state. |
| AND-AR-11 | Thermal/battery | Run a 15-minute continuous session. | No crash; record FPS, thermal state, battery change, and tracking interruptions. |
| AND-AR-12 | Diagnostics export | Reproduce one warning and export the diagnostics bundle. | Bundle contains app/device context and relevant AR timeline without secrets or precise location unless explicitly consented. |

### 3.1 Video playback of AR recordings (slice S4)

Run these on one Android and one iOS phone. Not run yet; CI covers logic only (`docs/AR_ANIMATION_AND_VIDEO_PLAYBACK.md`, section 5).

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| VID-01 | Play a real recording | Record 10 s in the AR viewer, open the frame's media detail sheet, press play. | Picture appears in the right shape, plays to the end, shows "Replay" at the end. |
| VID-02 | Pause and seek | Pause, drag the seek bar, resume. | Seek lands near the chosen position; one seek per release; no stutter loop. |
| VID-03 | Background and return | Play, send app to background for 10 s, return. | No crash; either still paused or playing, but controls match what the screen shows. |
| VID-04 | Leave the sheet | Play, close the sheet, open the AR viewer. | Camera and tracking unaffected; no decoder left running (battery/thermal normal). |
| VID-05 | Missing file | Delete the recording's file (or clear app storage of the clip), press play. | "This video file is missing from your device."; no crash; no retry button. |
| VID-06 | Corrupt file | Replace the clip with a JPEG renamed `.mp4`, press play. | "This device cannot play this video format."; no crash. |
| VID-07 | Large font and TalkBack/VoiceOver | Set font to largest; enable the screen reader; operate play, pause and the seek bar. | Controls readable and reachable; seek bar speaks "0:05 of 0:10"; spinner is named while loading. |
| VID-08 | Silence | Play a recording while music is playing. | Music keeps playing; recording is silent. |
| VID-09 | Thermal | Loop play/replay for 5 minutes. | No crash; record thermal state and battery change. |
| VID-10 | Play on the AR card | Focus a frame with a recording in the AR viewer, tap it. | Video plays inside the card; tapping again pauses; camera preview and tracking keep running; record frame rate with and without playback. |
| VID-11 | Change focus while playing | Play, then focus another frame. | The first card stops and releases its decoder; only one card ever plays. |
| VID-12 | Tracking loss while playing | Play, cover the camera for 5 s. | Playback pauses when placement becomes unreliable and does not resume by itself. |
| VID-13 | Card with TalkBack/VoiceOver | Focus the card with the screen reader, use the Play action. | The card announces "Double tap to play the recording" and offers Play/Pause as an action. |
| VID-14 | Autoplay opt-in | Settings > Videos: turn autoplay on, focus a frame with a recording. Then turn it off and repeat; then turn it on with system reduce-motion enabled. | On: the focused card plays muted by itself, one card at a time, and stops when focus moves. Off (default): nothing plays until tapped. Reduce motion: no autoplay, tap still plays. A card the person paused stays paused. |
| VID-15 | Publish a recording as a video | Sign in, record 10 s in AR, post the frame with a nearby audience. On a second device signed in as a friend, stand within 20 m. | The sending device shows the frame as sent (not "Video is not ready"). The second device shows the frame with a cover image that matches the end of the recording (not blank or broken). A recording over 30 s shows "Video is too long to publish" until Settings > Videos > Allow longer videos is on (then up to 60 s goes). |
| VID-16 | Play a friend's published video | Needs VID-15 done and the backend with media type support deployed. On the second device (friend, within 20 m, signed in), open the AR viewer, focus the frame with the cover image and tap it. | The card shows the cover with a play hint; tapping shows a spinner, then the video plays inside the card (muted). Tapping again pauses. Nothing is downloaded before the tap (check data use) and autoplay does not start it even with Settings > Videos > Autoplay on. With airplane mode on, the tap shows "Could not load the video. Check your connection and try again." and tapping again retries once back online. After an admin takes the video down, the card shows "This video is not available to you." |
| AR-UX-01 | Getting-started card | On a fresh install (or after clearing app data) open the AR viewer near at least one frame you can see. Tap Got it. Close and reopen the viewer. Then open the HUD settings sheet and tap Show AR tips again. | The card appears above the action row with three tips and does not cover the focused frame or the tracking banner. After Got it it stays gone across reopening and app restarts. Show AR tips again closes the sheet and the card is back. With a frame focused, a trail running or a tracking problem showing, the card is not shown. Text scaled to the largest size stays readable and scrolls instead of clipping. |
| AR-UX-02 | Tracking guidance | In the AR viewer, cover the camera lens with a finger (or use a dark room), then point at a blank wall, then shake the phone quickly. Watch the tracking card at the top right each time. | Dark: "It is too dark…". Blank wall: "There is not enough detail…". Fast motion: "The phone is moving too fast…". Each clears once tracking resumes; when the engine gives no reason the general "Move the phone slowly…" advice shows. | Not run |
| ACC-01..04 | Capture accuracy | GPS settle, repeatability, heading and altitude checks | See `docs/AR_PLACEMENT_ACCURACY.md`, section Device checks. |
| ANI-01 | Idle motion runs | Place a 3D model whose memory has `idleMotion` set to `bob` (or `spin`, `breathe`). Look at it from 2 m. | It moves smoothly, stays on its anchor, and a photo frame next to it does not move. Frame rate stays comparable to a scene without motion. |
| ANI-02 | Reduce motion and tracking loss | Turn on the system reduce-motion setting and reopen the viewer; then, with it off, cover the camera for 5 s. | With reduce motion on the object stays still at its rest pose. Without it, motion pauses while placement is unreliable and does not jump when it resumes. |
| ANI-03 | Edit while moving | While a model moves, change its caption or its `idleMotion` value so the scene updates it. Then pause and resume the AR session. | The object keeps its position (no snap to an old pose), follows the new motion, and nothing moves while the session is paused. |


### 3.2 Native sensor availability and heading-reference checks (S7)

The app can query `ARController.queryDeviceSensorDiagnostics()` without creating an AR session. It reports hardware/API availability only; it does not start sensor streams or request permissions. Record the returned provider, sensor availability map, `headingReference`, and `calibrationPhase` with the test run. The native adapters intentionally return `unknown` for heading reference and calibration until those properties are established by a device measurement.

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-01 | Android sensor inventory | On each physical Android test device, query diagnostics before opening the AR viewer. Repeat after opening and closing AR once. | Accelerometer, gyroscope, magnetometer and rotation-vector availability match platform hardware inventory; no permission prompt, sensor stream or session is started by the probe. Missing SensorManager data remains unknown. |
| SEN-02 | iOS motion inventory | On each physical iPhone, query diagnostics before opening the AR viewer. | Core Motion and Core Location availability fields are returned; no location permission prompt or location update is started. Unsupported API families remain unknown, not false. |
| SEN-03 | North-reference verification (ACC-08) | In an open-sky location, face a surveyed/map-verified true bearing. Record the app's raw compass reading and the device sensor diagnostic snapshot. Repeat on Android and iOS; repeat iOS with location permission denied. | The observed offset is recorded with device/OS/app SHA. Do not infer magnetic/true reference from hardware availability. Keep `headingReference` unknown and do not apply declination until the platform behavior is demonstrated and documented for each supported OS/device class. |
| SEN-04 | Magnetic disturbance | Repeat the known-bearing check near and away from steel structures/vehicles; record heading spread and any available platform calibration indication. | Disturbance is visible in measured spread; hardware presence is not treated as calibrated. Do not invent a calibration state when the platform does not provide one. |
| SEN-05 | Permission and privacy | Query diagnostics with location permission denied and with location services disabled. | The probe does not request location permission or expose coordinates, raw sensor samples, sensor vendor identifiers or sensor history. Location-heading availability may differ, but unknown remains distinct from unavailable. |

These checks do not yet stream live compass/IMU samples into `ARHeadingFusion`; that integration is a later slice after ACC-08 verifies the north reference and device behavior.

## 4. Measurements to record

Do not treat proposed targets as current performance claims. Establish a baseline first.

Record:

- Time from opening viewer to camera preview.
- Time to first valid AR frame.
- Time to first tracked plane.
- Render FPS and frame-time percentiles, if exposed by the runtime.
- Tracking state transitions and total tracking-loss duration.
- Anchor count and tracked-anchor count.
- Native session creation/destruction counts, where available.
- Memory and battery at start and end.
- Device thermal state.
- Crash, ANR, and plugin/platform exceptions.

After collecting at least three repeat runs per scenario, define device-class targets from observed data. Use a 30 FPS rendering target only where the device/runtime configuration supports it.

## 5. Defect report template

Copy this template into a GitHub issue for each reproducible failure:

```text
## Summary
[One sentence]

## Environment
- Device/model:
- Android version:
- App commit SHA:
- Flutter/Dart version:
- ARCore / Google Play Services for AR version:
- Build mode:

## Reproduction
1.
2.
3.

## Expected
[Expected behavior]

## Actual
[Observed behavior]

## Frequency
[ x / y runs ]

## Measurements
- Camera startup:
- First frame:
- Tracking loss duration:
- FPS/frame time:
- Thermal/battery:
- Anchor count:

## Diagnostics
[Attach exported bundle; redact personal data]

## Severity
[Blocker / High / Medium / Low]
```

## 6. Exit criteria

The Android AR v1 device-validation milestone is complete when:

- All applicable AND-AR-01 through AND-AR-12 scenarios have recorded results.
- No reproducible crash or camera/session ownership leak remains in the core flow.
- Unsupported device capabilities are surfaced instead of silently treated as available.
- Tracking interruption and recovery states are observable.
- At least one mid-range physical Android device completes the core camera → plane → anchor → walk-around flow.
- Known limitations and device-specific failures are documented.
- A baseline diagnostics bundle can be attached to a GitHub issue.

## 7. Follow-up engineering order

Use the physical-device findings to select the next code changes. Expected candidates:

1. Fix camera/session lifecycle defects found in AND-AR-01 through AND-AR-09.
2. Improve tracking-state propagation and runtime health reporting.
3. Add missing device/runtime telemetry.
4. Improve anchor persistence only after confirming the provider's persistence contract.
5. Evaluate relocalization and map recovery using recorded real-device sequences.

Do not start loop closure or advanced map optimization solely because they appear on a roadmap. First establish repeatable real-device evidence that the current tracking pipeline is the limiting factor.

### SEN-06 — Live motion stream lifecycle and units

- On Android and iOS, subscribe to ARController.onSensorObservation and confirm accelerometer, gyroscope and magnetometer samples arrive when the corresponding hardware is available.
- Confirm accelerometer values use m/s², gyroscope values use rad/s, and magnetometer values use µT; compare axis signs/orientation with a controlled device movement before any fusion.
- Confirm sample timestamps are monotonic at the native source and UTC observation times are plausible; do not compare native monotonic timestamps across devices or boots.
- Cancel the subscription and verify native updates stop. Background/pause the AR session and verify samples stop; resume and verify an active subscription resumes.
- Record device model, OS version, app SHA, sensor availability and observed rate. Do not record raw sample histories in issue reports unless a separately approved test purpose requires them.
- This check does not establish compass north reference. Complete ACC-08 independently before enabling magnetic-to-true correction.


## 8. Live sensor stream lifecycle (S8)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-06 | Listener start/stop | Attach to `onSensorObservation`, collect for 10 seconds, cancel, then wait 10 seconds. | Samples arrive only while subscribed; no continuing callbacks after cancellation. |
| SEN-07 | Background pause | Subscribe, background the app, wait 10 seconds, then foreground it. | Sensor callbacks stop while paused and resume only if the Dart subscription remains active. |
| SEN-08 | Repeated subscriptions | Attach/cancel five times, including while AR is paused and resumed. | No duplicate streams, crashes, or callbacks after cancellation. |
| SEN-09 | Units and timestamps | Compare accelerometer, gyroscope and magnetometer sample payloads on Android and iOS. | Units are explicit; timestamps are monotonic where supplied; missing timestamps/accuracy remain unknown. |
| SEN-10 | Sampling budget | Observe sample rates for each sensor over 30 seconds. | Native stream is bounded near 30 Hz per sensor and does not create an unbounded queue. |

Do not treat passing stream lifecycle tests as validation of compass north reference, heading accuracy, calibration, or spatial placement quality. ACC-08 remains a separate known-bearing device test.
## 9. Sensor fusion input gate (S9)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-11 | Sample completeness | Feed a window missing each required sensor in turn; then add duplicate sensor kinds. | Missing and duplicate samples are rejected with explicit reasons. |
| SEN-12 | Unit integrity | Supply each sensor with a mismatched unit and with non-finite values. | Invalid samples are rejected; no implicit unit conversion occurs. |
| SEN-13 | Freshness | Exercise future timestamps and samples older than the configured age bound. | Both are rejected; boundary behavior is deterministic. |
| SEN-14 | Clock alignment | Vary wall-clock and native monotonic timestamp skew independently. | Windows outside either configured skew bound are rejected. |
| SEN-15 | Magnetometer quality | Test unreliable, low, unknown, medium and high native accuracy states. | Only medium/high states pass the default gate. |

Passing this gate establishes only that a raw sensor window meets the configured input contract. It does not validate sensor axes, bias, gravity separation, magnetic interference, north reference, calibration, heading accuracy, or AR placement accuracy.


## 10. Magnetic disturbance screening (S10)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-16 | Stable magnetic field | Collect at least five fresh magnetometer samples while the phone is stationary in a known low-interference environment. | Record device/OS, sample rate, magnitude median and maximum deviation; nominal is only a screening outcome. |
| SEN-17 | Nearby ferromagnetic material | Repeat near and away from steel structures/vehicles, keeping device orientation and position controlled. | Record whether magnitude range/deviation changes; do not assume every disturbance changes magnitude detectably. |
| SEN-18 | Device rotation | Rotate the phone slowly through multiple orientations in a stable environment. | Magnitude remains within device-validated tolerance despite changing sensor-frame vector direction. |
| SEN-19 | Invalid/stale input | Exercise insufficient, future, stale, non-finite, wrong-unit and low/unknown-accuracy windows. | Each case returns an explicit unknown/rejection reason and never nominal. |
| SEN-20 | Threshold calibration | Repeat across representative devices, locations and environments; compare with a trusted reference instrument where available. | Set production thresholds from documented evidence; defaults are not promoted as universal limits. |

Passing SEN-16..20 does not establish compass north reference, heading accuracy, sensor calibration or placement accuracy. ACC-08 known-bearing validation remains independently required.


## 11. Gravity-referenced orientation estimator (S11)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-21 | Gravity initialization | Hold the device still in several known orientations and collect accelerometer/gyro pairs. | Estimator initializes only when acceleration magnitude is gravity-like; quaternion remains normalized. |
| SEN-22 | Gyroscope integration | Rotate the device around each device axis at controlled rates and durations. | Integrated rotation direction/magnitude agrees with independently measured motion within device-specific tolerance; record axis convention. |
| SEN-23 | Gravity correction | Hold still after controlled tilt, then introduce linear acceleration/shaking. | Gravity correction is applied only near gravity magnitude; dynamic acceleration degrades correction rather than being treated as gravity. |
| SEN-24 | Timestamp integrity | Exercise missing, negative, regressing, skewed and stale timestamps. | Explicit rejection reason; no integration across invalid intervals. |
| SEN-25 | Integration gap and reset | Pause sensor delivery beyond the configured integration interval, resume, then explicitly reset. | Gap does not produce a large integrated jump; estimator reports degraded/re-reference behavior and reset returns to uninitialized. |
| SEN-26 | Axis and handedness verification | Compare each device's native sensor axes with a documented physical rotation fixture. Repeat on Android and iOS. | Record OS/device-specific mapping and sign conventions before production provider wiring; do not assume identical native axes. |

SEN-21..26 are physical-device acceptance tests. A normalized quaternion or passing synthetic unit test does not establish calibrated orientation accuracy. This estimator has no yaw reference and must not be used for compass/geospatial heading or precision placement.


## 12. Stationary window and gyroscope bias assessment (S12)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-27 | Stable stationary window | Place the device on a mechanically stable surface in multiple orientations; collect paired accelerometer/gyroscope windows. | Fresh, aligned windows may classify stationary; record device, OS, sample rate and reported statistics. |
| SEN-28 | Constant rotation | Rotate at controlled low and high rates while keeping acceleration magnitude near gravity. | Mean gyro-rate threshold rejects rotation; no bias candidate is exposed. |
| SEN-29 | Oscillatory motion | Apply controlled back-and-forth rotations with near-zero mean angular velocity. | Vector gyro residual detects motion even when mean gyro vector approaches zero. |
| SEN-30 | Linear acceleration/vibration | Apply translation and vibration while monitoring acceleration magnitude mean and variation. | Non-gravity or unstable acceleration prevents stationary classification. |
| SEN-31 | Window integrity | Exercise insufficient/mismatched samples, invalid units, non-finite values, stale/future data, timestamp regression and sensor-pair skew. | Each invalid window returns an explicit unknown reason and no bias candidate. |
| SEN-32 | Bias repeatability | Repeat stationary windows across orientations, temperatures, device restarts and representative devices; compare with a controlled reference procedure. | Document repeatability and drift before considering any calibration persistence or correction. |

SEN-27..32 validate only a short-window stationarity screen and candidate zero-rate gyro bias. A passing window is not proof of complete physical stillness, a persistent calibration, orientation uncertainty, or production accuracy. Do not apply the candidate to live samples or feed it into the orientation estimator until repeatability, temperature behavior, device-specific thresholds and recovery policy are validated.


## 13. Gyroscope calibration lifecycle (S13)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-33 | Multi-window calibration | Provide independent stationary windows at controlled intervals. | Calibration remains in progress until both minimum window count and minimum elapsed span are satisfied. |
| SEN-34 | Candidate repeatability | Vary candidate bias vectors within and beyond configured limits. | Consistent candidates calibrate; outlier candidates clear evidence and degrade lifecycle. |
| SEN-35 | Timing integrity | Test stale/future evidence, duplicate/regressing times and gaps beyond maximum. | Invalid evidence never advances calibration. |
| SEN-36 | Expiry | Query `snapshotAt(now)` before and after the expiry deadline. | Calibration is unusable at and after expiry; new calibration requires fresh windows. |
| SEN-37 | Interruption and drift | Interrupt sensor delivery/session; then test post-calibration candidate drift. | Calibration is invalidated and cannot be reused without a fresh evidence sequence. |
| SEN-38 | Temperature/device repeatability | Repeat calibration over representative device models and temperature ranges against a reference. | Record bias drift and repeatability before approving persistent storage or live correction. |

SEN-33..38 validate the lifecycle state machine only. They do not establish a complete IMU calibration procedure or justify automatic bias subtraction.


## 15. Sensor coordinate convention validation (S16)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-50 | Explicit axis mapping | Apply known positive and negative basis-vector inputs through each approved device/provider mapping. | Output axes and signs match the documented physical convention; no implicit mapping is used. |
| SEN-51 | Proper rotation validation | Supply orthonormal right-handed, reflected, scaled, and non-orthogonal matrices. | Only finite orthonormal matrices with determinant +1 are accepted. |
| SEN-52 | Inverse and composition | Compare sequential transforms with composed transforms, then apply the inverse. | Results agree within the documented numeric tolerance and frame IDs remain continuous. |
| SEN-53 | Observation metadata | Transform accelerometer and gyro samples with native timestamps and accuracy metadata. | Vector components change as expected; kind, unit, accuracy, wall-clock time, and native timestamp are unchanged. |
| SEN-54 | Display and camera alignment | Rotate the physical device through supported display orientations and compare sensor axes to a camera-frame reference fixture. | Provider-specific mappings remain correct for every tested orientation; no physical alignment claim is made from unit tests alone. |

SEN-50..54 validate the transform primitive and the provider mapping fixture. They do not establish native camera extrinsics or universal Android/iOS conventions; record device model, OS, provider version, display rotation, fixture, and app SHA for every hardware run.
## 16. Native sensor frame provenance (S17)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-55 | Android frame identity | Subscribe to Android accelerometer, gyroscope, and magnetometer observations. | Every sample carries `android.sensor-event.device`; values and timestamps are otherwise unchanged. |
| SEN-56 | iOS frame identity | Subscribe to iOS accelerometer, gyroscope, and magnetometer observations. | Every sample carries `ios.core-motion.device`; values and timestamps are otherwise unchanged. |
| SEN-57 | Backward compatibility and frame isolation | Decode legacy samples without frame IDs; compare observations from different provider IDs. | Missing identity remains unknown; cross-provider values are not treated as frame-equivalent without an explicit verified transform. |

SEN-55..57 validate metadata transport only. They do not validate axis directions, display rotation, sensor-to-camera extrinsics, or physical calibration. Those require provider-specific reference fixtures and device testing.
## 14. Orientation quality and heading evidence (S14)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-39 | Tilt-only classification | Initialize S11 with gravity and gyro observations, without heading input. | Fresh estimator reports `tiltOnly`; yaw remains `unobservable`; no numeric confidence is emitted. |
| SEN-40 | Estimator lifecycle | Exercise uninitialized, degraded, stale and future-dated estimator snapshots. | Results are unavailable/degraded with explicit reasons; none support tilt-only operations. |
| SEN-41 | Sensor input rejection | Supply a fresh estimate alongside a rejected S9 input assessment. | Overall orientation state is degraded; a valid estimator snapshot cannot mask rejected required evidence. |
| SEN-42 | Heading reference and freshness | Test true, magnetic, grid and unknown references plus stale/future observations and missing uncertainty. | Only fresh, known-reference observations with explicit uncertainty are exposed as heading evidence; reference is preserved without implicit conversion. |
| SEN-43 | Magnetic disturbance gate | Supply magnetic heading with unknown, nominal and disturbed magnitude assessments. | Unknown, stale, future-dated or disturbed conditions do not expose magnetic heading evidence; only a fresh nominal result passes this limited screening gate. |
| SEN-44 | Calibration boundary | Provide calibrated, expired and absent gyro calibration snapshots. | Calibration usability is diagnostic only; no bias subtraction, orientation upgrade or placement authorization occurs. |

SEN-39..44 validate the assessment contract, not physical orientation accuracy. A heading evidence flag is not a fused yaw solution. True-bearing fixtures, magnetic north-reference verification, device-axis mapping and field disturbance checks remain physical-device requirements before heading fusion.
## 15. Calibrated gyro integration and recovery (S15)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-45 | Bias subtraction | Calibrate on a stationary device, then integrate a known gyro rate with injected bias. | Only the calibrated vector bias is subtracted; integrated angular change matches the bias-adjusted rate within a device-specific acceptance bound. |
| SEN-46 | No calibration | Run estimator without stationary calibration evidence. | Raw gyro integration remains explicit and compensation flag stays false. |
| SEN-47 | Expiry | Continue updates across the calibration expiry deadline. | Bias compensation stops at and after expiry; stale snapshots are not reused by the pipeline. |
| SEN-48 | Interruption recovery | Pause/lose sensor stream, call pipeline `interrupt()`, then resume. | Estimator restarts uninitialized and calibration is invalidated; fresh stationary evidence is required before compensation resumes. |
| SEN-49 | Calibration stability | Compare repeated stationary windows across device models and temperature ranges. | Record bias repeatability and drift before production thresholds or automatic enablement are approved. |

SEN-45..49 are physical acceptance tests. The deterministic unit tests verify lifecycle wiring and fail-closed behavior, not real-world gyro calibration accuracy.


## 17. Display orientation provenance (S18)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-58 | Orientation serialization | Round-trip each supported orientation plus unknown through the metadata map. | Enum, timestamp, source and optional display identity are preserved; malformed values are rejected. |
| SEN-59 | Freshness boundary | Evaluate just-before, exactly-at, stale and future observation times. | Only non-future observations within the configured age are fresh. |
| SEN-60 | Display lifecycle | On each supported Android/iOS device, rotate, resize, switch scenes/windows and change active display while recording the platform-reported orientation. | Source and display identity are explicit; unknown/transitional states are retained rather than guessed. |
| SEN-61 | Axis mapping isolation | Compare raw native sensor vectors before and after display rotation. | Sensor-frame values remain unmodified; any later display-frame mapping requires a separately documented and physically verified transform. |

SEN-58..59 are covered by deterministic contract tests. SEN-60..61 require native adapter implementation and physical-device validation; this slice does not claim those checks passed.


## 18. Native display orientation association (S19)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-62 | Android orientation snapshot | Rotate a device through supported orientations while streaming sensors; record resource orientation, raw Display.rotation and display ID. | Every sample includes callback-time metadata; unavailable Activity/configuration is unknown; no left/right inference is made from raw rotation alone. |
| SEN-63 | iOS scene orientation | Rotate a device and exercise foreground/background and multi-scene states while streaming Core Motion. | A unique foreground-active scene reports its interface orientation; ambiguous/no active scene reports unknown. |
| SEN-64 | Sensor-vector invariance | Compare native sensor vectors and timestamps across display rotations. | Values, units, coordinateFrameId and native timestamps remain unchanged; only nested display metadata varies. |
| SEN-65 | Lifecycle and delivery ordering | Rotate while samples are queued, pause/resume, detach/reattach Activity, and switch scenes. | Each sample retains the snapshot captured in its callback; no stale cached orientation is reused after lifecycle changes. |

SEN-62..65 require Android/iOS builds and physical-device execution. The adapter code does not claim these hardware scenarios passed.


## 19. Verified sensor-to-display mapping (S20)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-66 | Basis-vector fixture | For each exact device model, OS/provider version and supported orientation, inject or physically establish +X, +Y and +Z reference directions; record the expected mapped vectors. Repeat negative axes. | Every mapped basis vector and sign matches the documented fixture; only proper rotations are accepted. |
| SEN-67 | Profile identity isolation | Attempt resolution with a different model, platform, native sensor frame, display ID and orientation adapter source. | Every mismatch returns no transform; no family-level or prefix-based fallback occurs. |
| SEN-68 | Orientation lifecycle | Rotate, resize, switch display/scene, background/foreground and exercise unknown/transitional states while sampling. | Only a fresh, exact, known orientation mapping resolves; stale, future, unknown and unmapped orientations fail closed. |
| SEN-69 | Output frame and invariance | Transform accelerometer/gyro samples and compare kind, unit, accuracy, wall-clock time, native timestamp and output frame ID. | Vector is mapped once; output frame is the declared display frame; all non-vector sample metadata is preserved. Camera alignment is not inferred. |

SEN-66..69 require device-specific fixture records and physical-device execution. Synthetic tests cover contract matching and matrix behavior only; they do not establish any Android/iOS axis convention. No built-in production profile is approved by this slice.

 
## 20. Verified sensor-to-camera extrinsics (S21)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-70 | Camera/lens identity | On each supported device, enumerate physical camera modules and lens identities; calibrate each separately. Attempt to resolve using another camera ID, lens ID, device model and platform. | Only the exact calibrated camera/lens/device tuple resolves; every mismatch fails closed. |
| SEN-71 | Extrinsic fixture | Use a documented rigid calibration rig with independently measured sensor-to-camera translation and rotation. Check positive and negative basis vectors and known points at multiple distances. | Direction vectors match rotation-only expectations; points match rotation plus metre-valued translation within the recorded fixture tolerance. |
| SEN-72 | Calibration lifecycle | Test calibration timestamp in the future, age beyond configured maximum, validity deadline and device/camera module replacement. | Future, stale, expired or replaced hardware calibration never resolves. |
| SEN-73 | Sample semantics | Transform accelerometer, gyroscope and magnetometer observations; separately transform known points. | Vector samples receive rotation only and preserve kind, units, accuracy and timestamps. Point transforms apply translation in metres. Display orientation metadata does not alter the camera extrinsic. |

SEN-70..73 require a physical calibration rig, per-camera evidence records and device execution. Deterministic tests validate contract behavior only; no camera calibration accuracy or production hardware mapping is claimed.


## 21. Verified camera intrinsics and lens distortion (S22)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-74 | Image geometry binding | Calibrate using a known sensor size, crop, output size and versioned image pipeline; vary each independently at resolve time. | Only the exact sensor/crop/output/pipeline tuple resolves. |
| SEN-75 | Projection fixture | Project independently surveyed 3D target points through pinhole and Brown–Conrady fixtures; compare against measured image pixels. | Pixel residuals meet the documented fixture tolerance; behind-camera and non-finite points are rejected. |
| SEN-76 | Calibration lifecycle and quality | Exercise future, stale, expired profiles and RMS/maximum reprojection errors above caller thresholds. | Every invalid lifecycle or quality case fails closed. |
| SEN-77 | Camera/lens isolation | Repeat calibration and resolution across physical camera modules and device models. | No profile is reused across a different device, camera ID or lens/module ID. |
| SEN-78 | Image pipeline changes | Change crop, rotation, resize, stabilization, binning or resampling implementation and pipeline ID. | A changed pipeline requires a separately verified profile; no implicit scaling/crop adaptation occurs. |

SEN-74..78 require independently measured target-board fixtures, actual camera image pipelines and per-device physical validation. Unit tests cover contract validation and projection arithmetic only; no calibration solver or physical accuracy is claimed.


## 22. Camera calibration capture and validation pipeline (S23)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-79 | Artifact integrity | Recompute SHA-256 from retained original image bytes; mutate, replace and remove evidence artifacts. | Stored digest matches source bytes; tampered/missing evidence is detected and cannot be approved. |
| SEN-80 | Target detection | Capture known calibration targets under varied distance, tilt, lighting, blur, glare and partial occlusion. | Detected corner identities/counts match independently known target geometry; ambiguous detections are rejected. |
| SEN-81 | Image quality metrics | Correlate target coverage, documented sharpness metric and saturation fraction with independently reviewed good/bad captures. | Policy thresholds separate unacceptable captures without silently changing metric versions. |
| SEN-82 | Reprojection validation | Compare solver residuals and weighted aggregate RMS/max against independently measured target-board fixtures. | Residual evidence is complete and correctly associated with accepted frames; thresholds reject outliers and biased solutions. |
| SEN-83 | Human approval lifecycle | Exercise pending, approved, rejected and revoked decisions; attempt publication with missing reviewer, wrong digest/session and stale validation. | Only authenticated, audited approval for the exact validated profile/session can publish; rejection/revocation blocks use. |

SEN-79..83 require real image artifacts, a calibration solver, independent target-board measurements, authenticated review and backend enforcement. The S23 contract and unit tests do not claim these physical/security checks passed.


## 23. Calibration profile registry and runtime resolver (S24)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-84 | Exact identity lookup | Register and activate a profile, then vary platform, exact device model, camera ID, lens/module, sensor frame and camera frame independently. | Only the complete exact identity resolves; no family, prefix or nearest-profile fallback occurs. |
| SEN-85 | Atomic calibration bundle | Mix intrinsics and extrinsics from different camera frames, lenses, device models, calibration times or validity deadlines. | Incompatible bundles are rejected at construction; runtime never returns one component without the other. |
| SEN-86 | Review and evidence binding | Attempt registration with pending/rejected review, wrong profile digest, wrong validation session or unaccepted residual report. | Only accepted S23 validation plus explicit digest/session-bound approval can be registered. |
| SEN-87 | Activation, expiry and revocation | Exercise draft, active, expired and revoked entries; test exact validity deadline and revocation immediately before resolution. | Draft/revoked/expired profiles never resolve; deadline is exclusive; revocation takes effect immediately in the registry instance. |
| SEN-88 | Ambiguous active versions | Activate two exact-identity versions simultaneously and request resolution. | Resolver returns an ambiguity failure; it never chooses newest, highest version or insertion order. |
| SEN-89 | Image pipeline and quality gates | Change crop, resize, output dimensions, pipeline ID and reprojection thresholds. | Any mismatch or excessive residual fails closed without returning partial calibration. |
| SEN-90 | Registry audit integration | Persist lifecycle events, restart registry, tamper with event history and test actor authentication/authorization. | Backend provides durable, authenticated and tamper-evident audit; in-memory event records alone are not treated as a security boundary. |

SEN-84..90 require backend persistence/security integration and physical per-device calibration fixtures. Unit tests cover the Dart contract only; they do not establish hardware accuracy, authenticated actors, durable audit or marketplace distribution.


## 24. Trusted calibration distribution service (S25)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-91 | Publisher package signature | Publish valid payload, then alter one payload byte, digest, publisher key ID or signature. | Only exact raw-payload SHA-256 signed by a configured publisher key is accepted. |
| SEN-92 | Independent reviewer approval | Alter reviewer key, reuse publisher key, change any signed identity/timestamp/session field, or change APPROVED to another decision. | Only an independently trusted reviewer signature over the complete exact profile attestation is accepted. |
| SEN-93 | Exact registry resolution | Vary platform, exact device model, camera, lens, sensor frame, camera frame and image-geometry fingerprint independently. | Only the full exact identity returns a package; no nearest-model or family fallback. |
| SEN-94 | Freshness and expiry | Exercise future calibration time, expired validity, exact exclusive deadline and max-age boundary. | Future, expired and over-age packages never resolve; expiry deadline is exclusive. |
| SEN-95 | Revocation and history | Revoke with valid/invalid publisher signatures, inspect ordered history, and attempt repeat revocation. | Revocation and event append are atomic; revoked packages stop resolving immediately. |
| SEN-96 | Active identity uniqueness | Publish two active versions for the same exact identity; revoke then publish a replacement. | Database permits at most one active exact identity; replacement requires prior revocation. |
| SEN-97 | Audit immutability and recovery | Attempt UPDATE/DELETE against registry events; test backups, restore and privileged DDL controls. | Ordinary DML cannot alter event history; production DB role cannot disable the trigger or own schema. Recovery preserves profile and event consistency. |

SEN-91..97 require deployed key management, PostgreSQL integration, service-token authorization, S24 client interoperability and physical per-device fixtures. Ed25519 unit tests alone do not establish those checks.


## 25. Calibration revocation synchronization and offline trust (S26)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-98 | Ordered event pagination | Publish/revoke profiles, page with small limits, replay a cursor and include transaction rollback gaps. | Events are strictly increasing; cursor advances only to the last delivered event; gaps are permitted but duplicates/regressions are rejected. |
| SEN-99 | Signature failure atomicity | Alter an event signature, key ID, digest or attestation field in a page. | Client rejects the complete page and does not advance cursor or partially apply tombstones. |
| SEN-100 | Digest-bound revocation | Sign a revocation for one profile digest, then substitute another digest or profile version. | Only the exact profile/version/digest/reason/actor attestation is accepted; revoked package is blocked. |
| SEN-101 | Offline freshness and clock rollback | Disconnect beyond configured max offline age; roll device clock behind last sync; test no prior sync. | High-precision use fails closed for missing/stale sync or invalid clock. |
| SEN-102 | Durable ledger recovery | Persist cursor and tombstones, restart, replay the last page and simulate partial storage failure. | Cursor and tombstones restore atomically; duplicate replay is idempotent at the storage boundary and no revoked cache entry reappears. |

SEN-98..102 require authenticated PostgreSQL integration, concrete Ed25519 verification, secure-storage transaction tests, server restore/cursor rollback tests and physical-device runtime wiring. The provider-neutral ledger tests do not claim those integrations are complete.


## 26. Calibration signing-key lifecycle and compromise recovery (S26b)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-103 | Manifest signature and canonicalization | Sign manifests with reordered key rows; alter a field, signature or pinned root ID. | Canonical bytes are stable across key order; tampering, unknown root and invalid signature reject the entire manifest. |
| SEN-104 | Manifest anti-rollback | Replay an older generation, regress issue time or restore an old persisted snapshot. | Generation and issue time never regress; host persistence rejects rollback before verification resumes. |
| SEN-105 | Planned key rotation | Publish replacement key and retiring old key with a cutoff; sign before and after cutoff. | Pre-cutoff signatures remain valid during overlap; signatures at/after cutoff are rejected. |
| SEN-106 | Emergency compromise | Mark an active or retiring key revoked while presenting otherwise valid old signatures. | Revocation overrides all overlap and all signatures from that key are rejected immediately after manifest acceptance. |
| SEN-107 | Purpose and validity isolation | Use publisher key for reviewer signature, unknown key, not-yet-valid and expired key. | Every wrong-purpose, unknown or out-of-window key is rejected. |
| SEN-108 | Offline manifest freshness | Disconnect past manifest max age and roll local clock backwards. | Runtime trust rejects key verification when manifest is stale or clock is invalid. |

SEN-103..108 require concrete Ed25519 interoperability, secure-storage anti-rollback testing, backend trust-manifest distribution and device-level restart tests. The provider-neutral tests do not establish those production integrations.


## 28. Calibration trust-manifest distribution (S26d)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-114 | Manifest envelope integrity | Submit canonical payload with mismatched generation, root ID, issue/expiry timestamp, malformed key row or unsorted key IDs. | API rejects the request; no manifest generation is persisted. |
| SEN-115 | Monotonic publication | Concurrently publish the same or lower generation after a higher generation is committed. | Only a strictly higher generation is accepted; concurrent lower/equal writes conflict. |
| SEN-116 | Immutable manifest history | Attempt UPDATE or DELETE on a published manifest using the application DB role. | Trigger rejects mutation; exact prior payload and signature remain available. |
| SEN-117 | Client-side root verification | Serve a tampered payload/signature or a manifest signed by an unpinned root. | Client pinned-root verifier rejects it and does not advance trust generation. |
| SEN-118 | Expiry and distribution outage | Withhold a newer manifest or serve an expired generation. | Client freshness/expiry policy rejects high-assurance use; server availability is not treated as trust evidence. |

SEN-114..118 require backend PostgreSQL integration tests and client pinned-root verification tests. Registry storage does not establish signature validity.
## 27. Atomic calibration trust runtime (S26c)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-109 | Restore-before-use | Start with no snapshot, a valid snapshot and a malformed/pinned-root-mismatched snapshot. Attempt updates before restore. | Updates are rejected before restore; valid state restores as one snapshot; malformed or wrong-root state fails closed. |
| SEN-110 | Atomic manifest commit | Inject storage failure while applying a newer signed manifest. | Manifest generation and keys remain unchanged in memory and storage; no partially updated trust state is visible. |
| SEN-111 | Atomic revocation commit | Apply a page containing revocations and inject failure between serialization and durable commit. | Cursor and all tombstones remain at the previous revision; no cursor-only advancement occurs. |
| SEN-112 | Concurrent writers | Race two updates using the same expected snapshot revision. | At most one compare-and-swap succeeds; losing runtime does not publish its candidate state. |
| SEN-113 | Restart and anti-rollback | Restart after a manifest update and revocation page; restore an older revision, generation or cursor. | Complete state restores consistently; rollback-resistant host storage rejects any older snapshot before calibration use. |

SEN-109..113 require platform storage adapters, durable crash-injection tests and rollback-resistant device validation. Dart contract tests do not establish secure-storage guarantees or complete S24/cache interception.


### SEN-119 — Calibration profile runtime trust enforcement

A calibration profile must not be returned to precision-sensitive consumers until its exact-version publisher and reviewer signatures pass key-purpose/lifecycle checks and its evidence digest passes the current revocation ledger. Missing proof, stale trust state, wrong-purpose keys, invalid signatures, or revocation fail closed. The host must prevent direct untrusted resolver access and provide a vetted Ed25519 implementation.


### SEN-120 — Ed25519 primitive known-answer validation

Run RFC 8032 known-answer vectors for Ed25519 verification, plus modified-message, modified-signature and malformed-key/signature cases. The concrete verifier must accept raw 32-byte public keys and 64-byte signatures and return false on malformed inputs/provider exceptions. A separate backend-generated S25 Java-to-Dart fixture must prove byte-for-byte publisher digest and reviewer attestation interoperability before production release. Validate trust-manifest SPKI extraction independently.


## 29. Atomic root transition runtime (S26i)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-121 | Atomic root rotation | Apply a valid dual-signature root transition while injecting a durable-store failure. | The active root, manifest and revocation ledger remain unchanged until the full snapshot commits. |
| SEN-122 | Root recovery preservation | Apply recovery using the independent recovery root after manifest and revocation state have advanced. | The replacement root is persisted while manifest generation, revocation cursor and tombstones are preserved exactly. |
| SEN-123 | Restart after root transition | Restart with a committed nonzero root generation and the original recovery anchor provisioned. | The authenticated snapshot restores the rotated active root; an altered recovery anchor or generation-zero substitution fails closed. |
| SEN-124 | Manifest re-bootstrap after rotation | Rotate the root, then submit a higher-generation manifest signed for the old root and one signed for the new root. | The old-root manifest is rejected; only the new active-root manifest can restore trust use. |
| SEN-125 | Cross-instance concurrency | Race manifest, revocation and root-transition commits from separate runtime instances using one durable store. | Store-level CAS permits at most one writer per revision; no losing candidate becomes visible in memory. |

SEN-121..125 require crash-injection and cross-process host-storage tests, actual Ed25519 transition fixtures, secure-storage anti-rollback validation and restart testing. Provider-neutral contract tests do not establish those guarantees.


## 30. Calibration runtime access enforcement (S26j)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-126 | Restore-before-resolution | Call the supported runtime access gateway before and after trust snapshot restore. | No calibration lease is returned before successful restore. |
| SEN-127 | Reviewer attestation binding | Sign an otherwise valid but mismatched reviewer payload, changing profile ID/version, identity, geometry, digest, validation session or reviewer metadata. | The trusted resolver rejects the proof before returning a lease. |
| SEN-128 | Trust-state race | Rotate root, update manifest or apply revocation while publisher/reviewer signature verification is awaiting. | No lease is returned if the trust snapshot revision changes during verification. |
| SEN-129 | Cache revalidation | Re-read a remembered calibration request after key/profile revocation, root transition or manifest expiry. | Each read re-runs trust verification; no stale cached calibration object is returned. |
| SEN-130 | Lease freshness | Change trust revision or advance time beyond manifest/key/profile/revocation freshness while holding a lease. | Lease validation returns false before calibration is applied. |

SEN-126..130 require end-to-end S25 Java/Dart fixtures, cache-consumer audit, race tests and host integration tests. Provider-neutral contract tests do not establish application-wide bypass prevention.


## 31. S25 Java/Dart signature interoperability (S26k)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-131 | Shared publisher signature | Load the S25 golden fixture in Java and Dart, hash the exact UTF-8 profile payload and verify the publisher signature over raw digest bytes. | Both runtimes compute the same lowercase SHA-256 digest and accept the same 64-byte Ed25519 signature. |
| SEN-132 | Shared reviewer attestation | Reconstruct the exact 17-field reviewer attestation in Java and Dart and verify the fixture signature. | The canonical UTF-8 payloads are byte-identical and both runtimes accept the signature. |
| SEN-133 | Signature tampering | Change one reviewer-attestation field without re-signing. | Both runtimes reject the modified payload. |
| SEN-134 | Timestamp precision boundary | Publish whole-second, millisecond, microsecond and non-zero sub-microsecond timestamps. | The first three are represented exactly by Dart; non-zero sub-microsecond precision is rejected by the backend before signing. |
| SEN-135 | SPKI extraction | Load the S25 X.509 SubjectPublicKeyInfo fixture in Dart and verify signatures with the extracted raw key. | Only the exact 44-byte Ed25519 SPKI form is accepted; extracted key length is 32 bytes. |

SEN-131..135 use test-only golden keys and do not establish production key custody, secure manifest provisioning, consumer migration or physical calibration accuracy. Application-wide bypass and cache audits remain release gates.


## 32. Application calibration consumer boundary (S26l)

| ID | Scenario | Procedure | Pass criteria |
| --- | --- | --- | --- |
| SEN-136 | Manual anchor correction separation | Review the memory calibration screen and calibration review queue. | Manual east/north/up anchor corrections remain distinct from camera intrinsics/extrinsics profiles. |
| SEN-137 | No direct registry bypass | Run the app architecture test over `UI/jezaku/lib`. | No application source calls the low-level `ARCalibrationProfileRegistry.resolve` selector directly. |
| SEN-138 | No fabricated runtime bootstrap | Inspect app startup and providers while no authenticated profile client and secure trust store exist. | The app does not initialize a dummy/empty trust runtime or advertise camera calibration as active. |
| SEN-139 | Future trusted consumer contract | Review any new precision-sensitive camera calibration integration. | It uses exact identity, authenticated proof, restored atomic trust state, a fresh `ARTrustedCalibrationLease`, and immediate `revalidate` before applying. |

SEN-136..139 are application architecture and migration gates. They do not prove the absence of indirect or generated bypasses, and they do not claim production camera calibration is enabled. See `docs/AR_CALIBRATION_APP_CONSUMER_AUDIT_V1.md`.
