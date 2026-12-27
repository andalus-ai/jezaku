# Jezaku Memory Service

Stores camera-captured memories and projects public memories into nearby feeds and minimap dots.

`POST /memories` accepts capture position, altitude, heading, compass, optional `anchorType`, `gpsAccuracyMeters`, `pitchDegrees`, and `rollDegrees`. New clients should attach uploaded media with `mediaId`; the service resolves the media URL and thumbnail from the media service's `GET /media/{mediaId}/reference` (base URL `jezaku.memory.media-base-url`, env `JEZAKU_MEDIA_BASE_URL`, `http://localhost:8108` in dev; built-in seed media resolve without it; an id the media service does not know is a 404 and any other media-service failure is a 503, never a guess), checks ownership, snapshots media and moderation status, and only allows public memories when the linked media is approved. Raw `mediaUrl` and `thumbnailUrl` remain supported for legacy capture clients as external, unverified media. `PUT /memories/media/{mediaId}/snapshot` lets the media service refresh one linked media snapshot after moderation or deletion, while `PUT /memories/media/snapshots` accepts up to 100 media-event snapshots, deduplicates repeated media IDs by highest event sequence, reports unmatched and stale media IDs separately, and returns total affected memory counts for cursor-based sync from `GET /media/events`. Batch sync tracks the last accepted sequence per media ID so duplicate events are idempotent and stale older events cannot reopen rejected or deleted public memories. Linked public memories whose media is no longer approved are removed from public feed, nearby, and minimap surfaces while remaining readable by direct/owner flows. Memory responses, nearby dots, and minimap dots include `mediaStatus`, `moderationStatus`, `memoryAttachable`, and `publicMemoryEligible` so feed and camera clients can distinguish media-service-backed memories from legacy external media without a second lookup. `PATCH /memories/{id}/anchor` lets the owner refine those anchor fields after AR stabilization or a manual placement nudge, and `GET /memories/{id}/anchor/history?ownerId=...` returns the owner-only capture/refinement revision trail. Memory responses and nearby dots (`GET /memories/nearby`) also carry `mediaContentType` (for example `video/mp4` or `image/jpeg`) and `mediaDurationMillis` (recordings only), copied from the linked media when the frame is created, so a client can tell a recording from a photo without a second lookup; both are `null` for external URLs and for media whose type is unknown, and a client must not guess a kind from the URLs. For a recording, `thumbnailUrl` is the cover photo and `mediaUrl` (on the full memory response, not on dots) is the video file, so a client fetches `GET /memories/{id}` to play it. Responses include an `anchor` object with placement `quality`, `arReady`, current `revision`, `source`, and `updatedAt` so AR camera clients can distinguish reliable geospatial frames from softer discovery markers without always fetching history. `POST /memories` and `PATCH /memories/{id}/anchor` also accept optional `altitudeAccuracyMeters` (0.1 m - 10 km, how far off the altitude may be) and `headingSpreadDegrees` (0 - 360, how much the compass swung while the heading was sampled); both come back in the `anchor` object and are `null` when unknown. A refinement that moves the position, or turns the heading, without its own value clears the old one instead of keeping a stale accuracy.

The anchor `confidence` uses them when known (`AnchorConfidencePolicy` in `common`; clients that do not send them score exactly as before):

| Reason | When | Effect |
|---|---|---|
| `altitude_accuracy_good` / `_fair` / `_poor` | altitude accuracy ≤ 5 m / ≤ 15 m / above | poor lowers the score, adds the action `recapture_for_better_altitude` and rules out `high` |
| `orientation_unsteady` | compass spread above 8° | lowers the score, adds `calibrate_compass` |
| `orientation_unreliable` | compass spread above 30° | lowers the score, adds `calibrate_compass` and rules out `high` |

These values only lower confidence from `high` to `medium`; they never take a frame to `low` on their own, so `anchor.arReady` (true unless the level is `low`) is unchanged by them. Non-finite or negative values count as unknown. The camera seed overlay has no such values and is unaffected.

Core endpoints:

- `POST /memories`
- `GET /memories/{id}`
- `PATCH /memories/{id}/anchor`
- `GET /memories/{id}/anchor/history`
- `PUT /memories/media/{mediaId}/snapshot`
- `PUT /memories/media/snapshots`
- `GET /memories/nearby`
- `GET /memories/minimap`
- `GET /memories/feed` (`limit`, `cursor`)
- `GET /memories/users/{userId}`
- `DELETE /memories/{id}`

This project uses Quarkus, the Supersonic Subatomic Java Framework.

If you want to learn more about Quarkus, please visit its website: <https://quarkus.io/>.

## Who can read a memory

An authenticated caller always reads their own memories. Anyone else sees a memory only if it is shared with them:

- `public` (and approved media): everyone except people the owner blocked.
- `friends`: the owner's direct, unblocked friends. The service asks the social service (`POST /social/relationships/context/batch`, scope `social:audience`, this service's own token) and applies the answer to `GET /memories/{id}` and `GET /memories/users/{userId}`.
- `private`: the owner only.

A memory a caller may not see looks absent (404). `jezaku.memory.friends-visibility.enforced` (default `false`) switches the friend lookup on; while off, `friends` memories are visible to their owner alone. If the social service cannot be reached the lookup returns nothing, so `friends` memories stay hidden (fail closed) while public ones are unaffected. Configure `jezaku.memory.social-base-url`, `jezaku.auth.service-secret` and the `social:audience` scope in production.

### On-site viewing

Other people's memories are read only on site. With `jezaku.memory.on-site-view.enforced=true` (production; off by default) an authenticated caller reads their own memories from anywhere, and anyone else's only while within `jezaku.memory.on-site-view.radius-meters` (default 20) of the `lat`/`lng` they report:

- `GET /memories/{id}`: a non-owner without a position, or outside the radius, gets 404.
- `GET /memories/users/{userId}`: empty for anyone but that user; browsing a profile does not reveal frames.
- `GET /memories/feed`, `/nearby`, `/minimap`: the caller's own memories plus others' that are shared with them (public, or friends-only for friends) and within reach. `radiusMeters` can narrow the reach for others, never widen it; the caller's own memories still use the requested radius. With enforcement on, the caller's own non-public memories also appear in these listings.

Anonymous callers (authentication not enforced) are never restricted. The position is client-reported, so this stops browsing rather than a determined spoofer; it sits alongside the audience and moderation checks. The client enforces the same rule in `UI/docs/frame-visibility-and-roadmap.md` (`strict` mode).

### Frame look (`frameStyle`)

`POST /memories` accepts an optional `frameStyle`: the id of the look the owner gave the frame (for example `classic`, `oak`, `gold`). It is returned as `frameStyle` by `GET /memories/{id}`, the nearby dots, and the minimap dots, so other people's clients can draw a frame the way its owner chose; `null` means "use your default look".

- The service stores the id and does not know the catalog. Each client maps ids to looks and falls back to its default for an id it does not know, so new looks, including ones from appearance extensions, need no backend deploy.
- The value is trimmed and lower-cased. It must be 1-64 characters: letters, digits, `.`, `_` or `-`, starting with a letter or digit (`ext.acme.neon-glass` is valid). Anything else returns 400 `BAD_REQUEST` and nothing is saved. A blank value is stored as `null`.
- It is cosmetic only: it does not change who can see a frame, where, or whether it is moderated.
- `PATCH /memories/{id}/anchor` keeps the look as it is.
- `PATCH /memories/{id}/frame-style` with `{"ownerId": "...", "frameStyle": "gold"}` lets the **owner** change a published frame's look. The value follows the same rules as on create (invalid → 400 and the old look stays); `null` or a blank value restores the default look. Only the owner may call it (403 otherwise, 404 for an unknown frame). It touches nothing else: placement, audience and moderation stay as they are, so no spatial check runs. The response is the updated frame, like the anchor update.
- `PATCH /memories/{id}/details` with `{"ownerId": "...", "caption": "...", "visibility": "friends"}` lets the **owner** change a published frame's caption and/or audience; a missing field stays as it is, at least one is required (400 otherwise), a blank caption clears it, and an invalid or blank `visibility` is a 400 (a blank value never falls back to `public`). Making a frame **public** needs an approved photo, as on create (`public memory media must be approved`), unless it uses an external URL; narrowing to friends/private is always allowed. 403 for anyone but the owner, 404 for an unknown frame. Placement, photo and look are untouched.

### Spatial publishing enforcement

Production defaults to `jezaku.memory.spatial-safety.enforced=true`. Before `POST /memories` persists a frame, and before `PATCH /memories/{id}/anchor` persists a relocation, Memory calls the Safety service's `POST /safety/spatial/evaluate` endpoint with activity `PUBLISH`. `ALLOWED` and `CAUTION` proceed; restricted outcomes return 403. Missing configuration, an unavailable Safety service, or an invalid evaluation response returns 503 and does not save the frame or anchor change.

Configure `JEZAKU_SAFETY_BASE_URL` (or `jezaku.memory.spatial-safety.base-url`) and grant the Memory service the `spatial:policy-evaluate` service-token scope. Local development and tests explicitly disable this remote check so offline demos and isolated tests continue to run; production must not disable it.

The policy is evaluated at the requested destination anchor. The coordinate is still device-submitted capture/placement data, not hardware-attested proof of the publisher's physical location. This check enforces rules against the stored placement but does not prevent GPS spoofing.

Before returning listing candidates, Memory first applies its existing audience, moderation, blocked-user, and on-site filters, then sends the remaining stored anchors to the Safety batch endpoint in one request (maximum 500 candidates). General feeds, nearby dots, and minimap dots use activity `DISCOVER`; another user's profile feed and individual non-owner detail use `RENDER`. The owner retains their own gallery and direct-read behavior. `ALLOWED` and `CAUTION` candidates remain visible; restricted, prohibited, and emergency-lockdown candidates are omitted. Missing, incomplete, malformed, or unavailable batch decisions fail the entire listing with 503 rather than returning partially evaluated results. Oversized candidate sets also fail closed; the global feed is paged so that it never sends more than one page of candidates (see "Global feed paging").

The Safety adapter uses the service-authenticated `POST /safety/spatial/evaluate/batch` endpoint and the `spatial:policy-evaluate` scope. The single-point `RENDER` check remains for individual detail reads. This is distinct from on-site visibility: on-site checks govern who may browse another person's content, while spatial `DISCOVER` and `RENDER` rules govern whether a stored anchor may be surfaced.

## Running the application in dev mode

You can run your application in dev mode that enables live coding using:

```shell script
./mvnw compile quarkus:dev
```

> **_NOTE:_**  Quarkus now ships with a Dev UI, which is available in dev mode only at <http://localhost:8080/q/dev/>.

## Packaging and running the application

The application can be packaged using:

```shell script
./mvnw package
```

It produces the `quarkus-run.jar` file in the `target/quarkus-app/` directory.
Be aware that it’s not an _über-jar_ as the dependencies are copied into the `target/quarkus-app/lib/` directory.

The application is now runnable using `java -jar target/quarkus-app/quarkus-run.jar`.

If you want to build an _über-jar_, execute the following command:

```shell script
./mvnw package -Dquarkus.package.jar.type=uber-jar
```

The application, packaged as an _über-jar_, is now runnable using `java -jar target/*-runner.jar`.

## Creating a native executable

You can create a native executable using:

```shell script
./mvnw package -Dnative
```

Or, if you don't have GraalVM installed, you can run the native executable build in a container using:

```shell script
./mvnw package -Dnative -Dquarkus.native.container-build=true
```

You can then execute your native executable with: `./target/memory-1.0.0-SNAPSHOT-runner`

If you want to learn more about building native executables, please consult <https://quarkus.io/guides/maven-tooling>.

## Related Guides

- REST ([guide](https://quarkus.io/guides/rest)): Build RESTful web services and APIs using Jakarta REST (formerly JAX-RS)
- REST Jackson ([guide](https://quarkus.io/guides/rest#json-serialisation)): Jackson serialization support for Quarkus REST. This extension is not compatible with the quarkus-resteasy extension, or any of the extensions that depend on it
- SmallRye Health ([guide](https://quarkus.io/guides/smallrye-health)): Monitor service health
- Messaging - Kafka Connector ([guide](https://quarkus.io/guides/kafka-getting-started)): Connect to Kafka with Reactive Messaging
- Reactive PostgreSQL client ([guide](https://quarkus.io/guides/reactive-sql-clients)): Connect to the PostgreSQL database using the reactive pattern

## Provided Code

### Messaging codestart

Use Quarkus Messaging

[Related Apache Kafka guide section...](https://quarkus.io/guides/kafka-reactive-getting-started)


### REST

Easily start your REST Web Services

[Related guide section...](https://quarkus.io/guides/getting-started-reactive#reactive-jax-rs-resources)

### SmallRye Health

Monitor your application's health using SmallRye Health

[Related guide section...](https://quarkus.io/guides/smallrye-health)

## Storage

Memories, their anchor history and the media-event cursor live in process memory by default (local development and the default tests), and are lost on restart. To keep them, switch the database on:

| Setting | Meaning |
|---|---|
| `JEZAKU_MEMORY_DB_ENABLED=true` | Activates the datasource and runs Flyway on start (`quarkus.datasource.active`, `quarkus.flyway.migrate-at-start`). The store follows this one switch: active means PostgreSQL, inactive means in-process memory. |
| `JEZAKU_MEMORY_DB_URL`, `JEZAKU_MEMORY_DB_USERNAME`, `JEZAKU_MEMORY_DB_PASSWORD` | Connection (defaults `jdbc:postgresql://localhost:5432/jezaku_memory`, `jezaku`/`jezaku`; production must override them). |
| `jezaku.memory.seed-demo-data` | Demo memories (`memory_seed_*`). Unset: on for the in-memory store, off when the database is active so demo rows never land in a real database. |

Schema: `memory`, `memory_anchor_history` (JSONB anchor snapshot per revision, removed with its memory), `memory_media_snapshot_progress`, created by `db/migration/V1__memory_store.sql` (plus `V2`, the feed index, and `V3`, unique anchor revisions). Only this service reads or writes these tables; other services use its API. Repository errors never include SQL, coordinates or row content.

Reads are narrowed in the store: a user's memories (`findByOwner`, owner index), the memories of one media item (`findByMediaId`, media index) and the area around a caller (`findWithin`, position index). `nearby` and `minimap` read only the bounding box of their radius (`GeoBounds.around`, in `common`; it contains every point within the radius, including across the antimeridian and at the poles, and the exact distance check still decides), so a request costs the memories near the caller, and only those positions are sent to the Safety service. Before this, every request sent every public memory to Safety, which accepts at most 500 positions per batch, so the listings would have failed closed (503) once more than 500 public memories existed anywhere.

### Global feed paging

`GET /memories/feed` returns memories newest capture first (ties: larger id first), one page at a time.

- `limit`: 1-100, default 50; anything else is a 400. Before paging the endpoint returned every public memory, so a caller that relied on that now gets the first 50 and must follow the cursor.
- `cursor`: the value of the previous response's `X-Next-Cursor` header. Opaque; a value this service did not issue is a 400. A cursor is a keyset position (capture time and memory id of the last candidate examined), not an offset, so memories added or removed between requests do not shift pages. It carries nothing about the viewer and never grants access: each page is filtered again for the caller.
- The body is unchanged, a JSON array. `X-Next-Cursor` is present only when candidates remain. Page on the header, not on the page size: a page can hold fewer entries than `limit`, even none, because candidates the Safety service refuses are skipped.
- Only one page of candidates at a time goes to the Safety batch check (never more than `limit` positions per check). If candidates are refused, the page is topped up from the next ones, with at most 5 checks per request; after that the page is returned as it is, with a cursor. A malformed or missing Safety answer still fails the request with 503.

The page is read from the store with a keyset query (`MemoryRepository.findFeedBatch`, served by `memory_feed_order_idx` on `captured_at DESC, id`), so a request no longer reads every memory. The store only orders and bounds the candidates: the audience, moderation and on-site filters still run in the service on each batch, and the cursor never grants access. A request reads batches of `max(2 x limit, 50)` rows, at most 10 batches (so it does at most 10 social lookups when the on-site rule is enforced); if everything in those batches is hidden from the viewer the page is empty and `X-Next-Cursor` points past them, so keep following the cursor. Memories without a capture time (the service always sets one) are not part of the feed. In PostgreSQL the id is ordered bytewise (`COLLATE "C"`) to match the service's order. The mobile app does not call this endpoint today (it uses `nearby` and `minimap`).

Anchor revisions are unique per memory: the store refuses a revision that is already taken (a unique index in PostgreSQL, a check under a lock in memory), and a refinement that loses that race takes the next free revision. If it still cannot after 8 attempts, `PATCH /memories/{id}/anchor` answers 409 and the client may retry. Migration `V3` renumbers any duplicates that the earlier count-based numbering may have left (oldest first, also in the stored anchor snapshot) before adding the index.

Known limits of this first persistent store, to be improved next: a refinement reads, changes and writes the whole memory row, so two simultaneous refinements of one frame still resolve as last write wins for the frame itself (their anchor revisions are now distinct and the history shows both). Existing in-memory data is not migrated (there is none to keep: the previous store was never persistent).

`JdbcMemoryRepositoryPostgresTest` runs against a real PostgreSQL container (Testcontainers, so Docker is needed for `mvn verify`).

