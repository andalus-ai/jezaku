# AR animation and video playback — design and slice plan

- **Status:** Proposal for review. No code yet.
- **Date:** 2026-12-13
- **Scope:** play, pause, loop and seek **video** and **model animation** on AR objects (frames and placed 3D models) in the Flutter app, with the engine and backend support they need.
- **Not in scope:** AI-generated content, audio tracks in recordings, live streaming, an asset marketplace.

"AR object" below means anything placed in the AR viewer: a photo/recording frame (`AnchorMemory` with `AnchorMediaType`) or a 3D model (`AnchorMediaType.arModel`, `ARNode` with an `ARModelAsset`).

## 1. What the repository has today

Findings from reading the code on `main` (2026-12-13); statements about native behaviour are from source reading, not device runs.

| Area | Today | Consequence |
| --- | --- | --- |
| Frames in the viewer | Flutter widgets (`ARAnchorMediaPlane`) positioned by projection over the camera view. They show a still preview (`Image.memory`) and a badge for recordings. | Video on a frame is a **Flutter** problem. No native work needed. |
| Recordings | `AnchorMediaType.arRecording` exists; the capture flow can record and publish. There is **no playback** anywhere in the app and no video player dependency. | Users can record but never watch their recording. This is the cheapest, most visible first slice. |
| Recording quality | Native encoders (Android MediaCodec, iOS/macOS AVAssetWriter) write video only, no audio. Web and Windows return a placeholder path, not a playable file. `ARRecordingResult.succeeded` alone does not prove a real file. | Playback must verify a real, decodable file and show an honest error state. |
| Backend media | `video/mp4` is an accepted upload content type, 100 MB cap, purposes `memory_photo` / `anchor_media`. Moderation status gates public use. | Remote video needs no new content type. Duration, poster and moderation of video need decisions (section 6). |
| 3D models | `ARModelAsset` (glb, gltf, obj, usdz, scn, reality), validation, an on-device model cache. Native renderers: Android `ARCoreGLRenderer` + `ModelMeshCache`, iOS Metal renderer, Web WebXR runtime. | No skeletal/clip animation code was found in the Android or iOS renderers. Model animation clips are a **native renderer feature** on every platform. |
| Engine animation | `ARAnimationPlayer`: Dart-driven transform tweens (position/rotation/scale keyframes, easing, wrap modes) at 60 Hz through the controller. | Usable today for simple motion (spin, bob). It is not glTF clip playback. |
| Rules | Frame visibility is decided only by `lib/features/ar_viewer/visibility/`; owner sees own frames anywhere, others only on site. | Playback must never decide, widen or bypass visibility. |

## 2. Principles

1. **Playback follows visibility, never the reverse.** If a frame is not visible by the rules, it is not built, so nothing plays. Playback state is never persisted into visibility, sync or moderation data.
2. **One rule object decides what may play.** A pure `PlaybackPolicy` (no Flutter, no plugins) answers "may this object play now?" from focus, visibility, reduced motion, app lifecycle, tracking quality, thermal/battery state and a decoder budget. The widgets only obey it. This is the part that can be fully unit-tested without a device.
3. **Quiet by default.** No autoplay with sound. Autoplay only for the single focused object, muted, and never when reduced motion is on or the user turned autoplay off. Everything else shows a poster frame.
4. **Bounded resources.** At most 2 active video decoders (configurable, device dependent). Leaving focus pauses and releases the controller after a short grace period. Playback stops when the app is backgrounded, the AR session pauses, or tracking is lost.
5. **Honest states.** Loading, buffering, ready, playing, paused, ended, error and unsupported are first-class, each with text and an accessible name. A missing or undecodable file shows a clear message, not an empty box.
6. **Accessible and localized.** Controls are at least 48 dp, have semantic labels and tooltips from the ARB files (English + Indonesian), respect reduced motion and large text. Video has no audio today, so no caption work is needed until audio exists.
7. **Packages stay generic.** `ar_engine` gets only generic animation contracts and a capability flag. Jezaku-specific rules (visibility, moderation, UI) stay in `UI/jezaku`.

## 3. Architecture

### 3.1 Shared playback core (pure Dart, in `UI/jezaku`)

```
PlaybackSource      what to play: local file | remote URL (approved media only) | model clip
PlaybackState       idle | loading | ready | playing | paused | buffering | ended | error(reason) | unsupported
PlaybackController  interface: load, play, pause, seek, setLooping, setSpeed, dispose; exposes state + position
PlaybackPolicy      pure function: PlaybackContext -> PlaybackDecision(allowPlay, allowAutoplay, reason)
PlaybackBudget      tracks active decoders; grants and revokes slots (focused object has priority)
```

`PlaybackContext` carries: `isVisible`, `isFocused`, `reducedMotion`, `autoplayEnabled`, `appInForeground`, `trackingStable`, `lowPower`, `activePlayers`. Decisions and reasons are plain enums so tests and diagnostics can assert them.

### 3.2 Video

- **Plugin:** add `video_player` to `UI/jezaku` only, behind a thin `VideoPlaybackController` implementing `PlaybackController`. Widget tests use a fake controller; the plugin is exercised on devices.
- **Sources:** local file first (own recordings resolved through `AnchorMediaResolver`, same path as photos). Remote playback only for media whose moderation status is `approved` and whose frame is visible; no download of rejected or pending media for other users.
- **Surfaces:** (a) frame detail sheet: inline player with poster, play/pause, scrubber, duration; (b) AR frame card: poster with a play affordance, muted autoplay only for the focused card when the policy allows, tap to open the detail player.
- **Poster:** use the existing preview image; add poster extraction later if a recording has none.
- **Integrity:** before playing, check file exists, non-zero size and a supported container; map failures to `error(reason)` (`missingFile`, `unsupportedFormat`, `decodeFailed`, `networkFailed`, `notApproved`).

### 3.3 Model animation

Two layers, in order of cost:

1. **Presets on today's engine (cheap):** declarative idle motion (`spin`, `bob`, `pulse`) built on `ARAnimationPlayer`. Works with every renderer that already supports transforms; no new native code. Must respect reduced motion and pause on tracking loss.
2. **glTF clips (expensive, native):**
   - Read clip names and durations from the GLB JSON chunk in **pure Dart** (`GlbAnimationReader`, testable with byte fixtures) and expose them in `ARModelAsset.metadata['animations']`.
   - New generic contract in `ar_engine`: `ARModelAnimationController` (`clips`, `play(clip, loop, speed)`, `pause`, `seek`, `state` stream) plus a capability flag `supportsModelAnimation` in `ARCapabilities`, so the app can hide controls on renderers that cannot skin.
   - Native implementation per platform (skinning and morph targets): Android GL renderer, iOS Metal renderer, then Web. Each platform ships behind the capability flag and a device validation entry; unsupported platforms keep the preset layer.
   - `ARModelAssetValidation` gains a warning when a model declares more clips or joints than a budget allows.

### 3.4 Backend (small)

- Media records gain optional `durationMillis` and `posterMediaId` for video (additive, nullable; clients that ignore them keep working).
- Moderation: video follows the same `moderationStatus` gate as images; the admin console needs a way to review a video (open decision, section 6).
- No new endpoint for playback itself: the existing media URL is used.

## 4. Slice plan

One slice per PR, each with tests. S1–S3 are pure Dart and need no device. Ordering is by value and risk.

| # | Slice | Package | Tests | Risk |
| --- | --- | --- | --- | --- |
| S1 | `PlaybackState`, `PlaybackPolicy`, `PlaybackBudget` (pure Dart) | jezaku | Unit: every policy branch, budget grant/revoke, reasons | Low |
| S2 | `GlbAnimationReader` + `ARModelAsset` animation metadata | ar_engine | Unit with GLB byte fixtures (with/without animations, malformed) | Low |
| S3 | `PlaybackController` interface, fake controller, playback widgets (controls, poster, error/loading states, semantics, l10n keys) | jezaku | Widget tests with the fake: states, 48 dp targets, semantics, Indonesian, reduced motion | Low |
| S4 | `VideoPlaybackController` with `video_player`; inline player in the frame detail sheet for recordings (local files) | jezaku | Widget tests via fake; file-integrity checks unit-tested | Medium (plugin, file formats) |
| S5a | AR object types and interaction rules (frame, model, mascot, milestone, direction arrow; intents, actions, dispatcher) — see `docs/AR_OBJECT_INTERACTION.md` | jezaku | Unit: types, registry, every dispatch rule | Low |
| S5b | AR viewer: frame card play/pause through the dispatcher (done for local recordings). Opt-in muted autoplay waits for S15 (the setting) | jezaku | Widget tests; visibility tests prove hidden frames build no player | Medium (viewer perf) |
| S6a | Idle-motion presets (`spin`, `bob`, `breathe`) and `ARIdleMotionController` in ar_engine, with reduced-motion and tracking-loss pause. Done; also fixes `ARAnimation.spin`, which never rotated | ar_engine | Unit: keyframes, clamping, rest-pose restore, controller state | Low |
| S6b-1 | Metadata-driven idle motion: `idleMotion` metadata (`"bob"` or `{kind, periodSeconds, heightMeters, fraction}`), `SceneIdleMotionCoordinator` (starts, changes and stops motion as scene syncs arrive; only 3D model objects, only when asked; photo frames never move). Done | jezaku | Unit: parser tolerance, coordinator add/update/remove/replace/dispose | Low |
| S6b-2 | Hooked into the viewer: `ViewerIdleMotion` owns the session's animation player, idle-motion controller and coordinator; the viewer's scene-sync sink (`_onNativeSceneSynced`, new part file) feeds it, and detaches it when the AR session pauses or the screen closes. System reduce-motion and placement-allowed feed `reducedMotion` / `trackingStable` at each sync. The coordinator now starts from `JejakuMemoryARScene.restNodeFor` (the scene's own node) and, after an `updated` sync, restarts without restoring, so a rewritten node is never overwritten by a stale copy. Done in code; **not device-checked** (see ANI-01..03 in `AR_DEVICE_VALIDATION_V1.md`) | jezaku, jezaku_ar | Unit: coordinator updates, `ViewerIdleMotion` (fake and real controller), `restNodeFor` | Medium: native scene lifecycle |
| S7 | `ARModelAnimationController` contract + `supportsModelAnimation` capability + test kit fake and contract check. Done; no renderer implements it yet, so the capability stays false everywhere | ar_engine, ar_engine_testkit | Unit + contract check run against the fake (and against a deliberately broken one) | Low |
| S8 | Android clip playback (skinning) behind the capability | ar_engine | Native unit where possible; **device validation required** | High |
| S9 | iOS clip playback behind the capability | ar_engine | **Device validation required** | High |
| S10 | Web clip playback. Decided as unsupported (product decision 7, mobile first): the WebXR backend sets `supportsModelAnimation: false` explicitly, `ARController.openModelAnimation` throws `ARNotSupportedException`, and apps show the poster or the static model. Tests lock the default. Revisit after S8/S9 are device-validated | ar_engine | Unit (capability default, unsupported backend). No browser work planned | Low |
| S11 | Backend: nullable `durationMillis` / `posterMediaId` on upload, media and reference responses; durations over 60 s rejected; poster must be the owner's active image. Done. A video without a duration is still accepted (old clients), so requiring one is a later decision | Backend/media | Unit (MediaMapper, MediaUploadRules) | Low |
| S12a | Backend: `GET /media/moderation/queue` (pending by default, filter by content type and purpose, oldest first, service-only scope). Done | Backend/media | Unit (queue rules) + resource tests incl. a user token getting 403 | Low |
| S12b | Admin console: media API client, review list with video preview, takedown through the existing moderation route. The admin app has no media client or screen yet, and no moderation contract was verified (see `admin-console-implementation-plan.md`), so this needs the gateway and an operator-auth decision first | jezaku_admin | Widget tests | Medium |
| S16 | App side of the video limits: `MediaApi.createUpload` sends `durationMillis` / `posterMediaId`; `assessVideoDuration` / `publishableDurationMillis` apply the 30 s cap and 60 s ceiling. Done. Done (S16b): the outbox can send a recording as a video (`FrameVideo`, `FramePublisher.uploadVideo` uploads the poster, then the MP4 with length and poster id; `FramePublishJobMapper.videoOf` applies the limits). A recording that may not go is held with a reason (`videoTooLong`, `videoNotReady`) and stays on the device. The Settings > Videos "Allow longer videos" switch (off by default, en + id) is wired to `AnchorMemoryJobSource.allowLongerVideos` and read at send time. S16d: the cover is the newest recorded frame, taken just before the recording stops (`ARViewerCaptureState.latestRecordingPoster` → `CaptureRecordingDraft.posterBytes` → the recording attachment's `bytes`; recordings are never shown as photos from it). **Switched on (S16f):** the media service now answers with the poster's URL as a video's `thumbnailUrl` (S16e), and `publishVideos: true` in the outbox providers, so a recording within the limits is sent as a video with its cover. Still to do on a device: VID-15. Remote playback of a published video is S17 | jezaku | Unit | Low |
| S17a | Backend half of remote playback: the memory service copies the linked media's `contentType` and `durationMillis` onto the frame when it is created, and `MemoryResponse` and the nearby dots return them as `mediaContentType` / `mediaDurationMillis` (both `null` for external URLs, seed media and anything unknown). A client therefore never has to guess "video" from the URLs. For a recording `thumbnailUrl` is the cover and `mediaUrl` the MP4; dots carry no `mediaUrl`, so the app fetches `GET /memories/{id}` when someone taps play (the on-site and moderation checks apply there). Frames created before this change have no value and stay photos. S17b (next) reads the two fields in `RemoteFrame` and plays the video from the card. Verified only by CI (no Maven build offline here) | jezaku | Unit | Low |
| S17b | App half of remote playback (merged, #338): `RemoteFrame` reads the media type and length; a published, approved video stays a photo attachment with its cover and gets `AnchorMediaAttachment.isRemoteVideo`; a focused tap on the card starts `VideoPlaybackController.remote`, which asks `GET /memories/{id}` for the address only at the tap (viewer's live position for the on-site rule; only an approved, active `video/*` with an http(s) address is fetched), then streams it through the same port, budget and states as a local recording. Refusal reads "not available", network problems retry with a fresh address, autoplay never streams. Device check VID-16 | jezaku | Unit, widget | Medium |
| S17c | Backend: the memory service resolved only built-in seed media, so `POST /memories` with a real `mediaId` found nothing. `HttpMemoryMedia` now reads the media service's reference endpoint (config `jezaku.memory.media-base-url`); `ConfiguredMemoryMediaResolver` tries seed media first, then the media service; 404 is "not found", other failures are 503. Without it S16/S17 cannot work end to end | jezaku | Unit | Medium |

Suggested first three PRs: S1, S3, S4. That gives users playback of their own recordings with the policy in place, before any native work.

## 5. Validation and quality gates

- **Unit/widget tests** as listed per slice; analyzer clean; Indonesian ARB parity test passes.
- **Device validation** (add rows to `docs/AR_DEVICE_VALIDATION_V1.md` when S4+ land): play a real recording on Android and iOS; play/pause/seek; background and return; tracking loss; reduced motion on; large font; screen reader reads controls and state; two videos in view (only the focused one plays); airplane mode for a remote source; thermal check after 5 minutes of looped playback.
- **Performance:** extend the existing `[ARViewerPerf]` stress profile with 1, 10 and 100 video frames in view; budget is no regression in the sampled total frame time when only posters are visible.
- **Nothing is reported as working** until it ran on a device; CI covers logic only.

## 6. Product decisions

Answered by the product owner on 2026-12-13. Where the answer left room, the reading taken here is marked **(reading)** and should be corrected if wrong.

| # | Question | Decision | Effect on the plan |
| --- | --- | --- | --- |
| 1 | Which videos? | Both the owner's own AR recordings and imported videos. | S4 plays local files from either source; import needs a picker + the same integrity check. Imported video is user-supplied content, so it takes the full moderation path. |
| 2 | Limits | 30 s to 60 s. **(reading)** Default cap 30 s; 60 s is the hard ceiling. Size stays under the existing 100 MB upload cap. | Duration check before upload; over-length video is rejected with a clear message or trimmed (trim UI is a later slice). Needs backend `durationMillis` (S11) so the server can enforce the ceiling too. |
| 3 | Audio | Yes, playback should eventually have sound. | New slice S13: audio capture, mute-by-default control, spatial audio. Until then everything is silent. Muted by default stays. |
| 4 | Autoplay default | Opt-in in Settings, off by default. | `PlaybackContext.autoplayEnabled` is fed from a new setting that defaults to false. An explicit tap always works. |
| 5 | Moderation | Existing admin ban/takedown mechanism applies. Visibility by default follows the user's decision; the admin can control everything. | Video stays behind the `approved`/moderation gate. S12 shows video in the admin console with takedown. Owner chooses visibility per video, admin overrides. |
| 6 | Model animation source | All sources are possible, and the admin can enable or disable each one. Default is the admin-curated catalog; a marketplace may come later. | Validation budgets are written for curated GLBs first. A source switch lives in admin settings (S14). S8–S10 are justified by a curated catalog; idle presets (S6) cover everything else. |
| 7 | Web and desktop | Mobile first. | Android and iOS are the target of S4–S9. Web and desktop show a poster and the unsupported state; no web/desktop playback work until mobile is validated. |

## 6.1 Slices added by these decisions

| # | Slice | Package | Notes |
| --- | --- | --- | --- |
| S13 | Audio: capture, mute-by-default, spatial audio | jezaku + native | After S4 and S5 are validated on devices. |
| S14 | Admin switch to enable/disable animated-model sources and video import | Backend + jezaku_admin | Default: curated catalog on, others off. |
| S15 | Settings: autoplay opt-in toggle (default off) | jezaku | Small; feeds `PlaybackContext.autoplayEnabled`. Done: the toggle exists and the AR card reads it. |

## 7. Risks

- Native clip playback (S8–S10) is the largest and least certain piece. The capability flag lets the app ship video and presets without it.
- Several simultaneous decoders can stall the AR camera on mid-range phones; the budget and posters-by-default rule exist for that reason.
- Video of bystanders is a privacy risk: playback inherits the existing visibility, moderation and report flows, and must not add a way to see content outside them.
- `video_player` platform behaviour differs (formats, seek accuracy); the file-integrity check and honest error states are required, not optional.
- **Process risk:** GitHub CI has not run a job since 2026-12-12 03:34 UTC. Code slices should start only after a green run on `main`.
