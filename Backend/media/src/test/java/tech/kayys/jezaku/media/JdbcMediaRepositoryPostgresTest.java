package tech.kayys.jezaku.media;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.test.common.QuarkusTestResource;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

/**
 * Exercises the PostgreSQL media store, its Flyway migration and the store selection against a real database.
 * Records written through the repository must read back unchanged.
 */
@QuarkusTest
// Without restrictToAnnotatedClass the container's datasource settings would reach every @QuarkusTest in this
// module and defeat the datasource-free tests.
@QuarkusTestResource(value = PostgresMediaTestResource.class, restrictToAnnotatedClass = true)
class JdbcMediaRepositoryPostgresTest {
    private static final Instant NOW = Instant.now().truncatedTo(ChronoUnit.MILLIS);

    @Inject
    MediaRepository repository;

    @Inject
    MediaMemorySnapshotSyncOpsStore syncOpsStore;

    @Inject
    JdbcMediaRepository jdbcRepository;

    private static String id(String prefix) {
        return prefix + "_" + UUID.randomUUID();
    }

    private static MediaRecord media(String mediaId, String ownerId, List<String> tags, Long durationMillis,
            String posterMediaId, Instant createdAt) {
        return new MediaRecord(
                mediaId, ownerId, "clip.mp4", "video/mp4", 1_204_224L, "sha-" + mediaId, "memory_video", tags,
                "memory_video/" + ownerId + "/" + mediaId + "/clip.mp4",
                "https://cdn.jezaku.local/media/" + mediaId + ".mp4", "active", "approved", createdAt,
                createdAt.plusSeconds(5), durationMillis, posterMediaId);
    }

    @Test
    void storesAreTheDatabaseStoresAndSeedMediaIsNotWrittenToThem() {
        // The injected stores are client proxies, so only behaviour tells the stores apart: a row written through
        // them must be visible to the JDBC store, which an in-memory store would not satisfy.
        String mediaId = id("media");
        repository.saveMedia(media(mediaId, "owner_a", List.of(), null, null, NOW));

        assertEquals(mediaId, jdbcRepository.findMediaById(mediaId).mediaId());
        assertNull(jdbcRepository.findMediaById("media_seed_courtyard"));
        assertNull(jdbcRepository.findMediaById("media_seed_rooftop"));
        assertNull(jdbcRepository.findMediaById("media_seed_pending"));
    }

    @Test
    void mediaRoundTripsWithAndWithoutOptionalFields() {
        MediaRecord video = media(id("media"), "owner_a", List.of("campus", "night"), 4_500L, "media_poster", NOW);
        MediaRecord photo = new MediaRecord(
                id("media"), "owner_b", "p.jpg", "image/jpeg", 10L, "sha", "memory_photo", List.of(), "key",
                "https://cdn.jezaku.local/p.jpg", "pending", "pending", NOW, NOW, null, null);

        repository.saveMedia(video);
        repository.saveMedia(photo);

        assertEquals(video, repository.findMediaById(video.mediaId()));
        assertEquals(photo, repository.findMediaById(photo.mediaId()));
        assertNull(repository.findMediaById("media_missing"));
    }

    @Test
    void savingMediaAgainUpdatesItInPlace() {
        MediaRecord original = media(id("media"), "owner_a", List.of("a"), null, null, NOW);
        repository.saveMedia(original);
        MediaRecord moderated = original.withModeration("rejected", "rejected", NOW.plusSeconds(30));
        repository.saveMedia(moderated);

        assertEquals(moderated, repository.findMediaById(original.mediaId()));
        assertEquals(1, repository.findAllMedia().stream().filter(m -> m.mediaId().equals(original.mediaId())).count());
    }

    @Test
    void uploadRoundTripsAndCompletes() {
        String uploadId = id("upload");
        UploadRecord upload = new UploadRecord(
                uploadId, "owner_a", "clip.mp4", "video/mp4", 0L, null, "memory_video", List.of("t1", "t2"),
                "key/" + uploadId, "https://upload.jezaku.local/uploads/" + uploadId, "https://cdn.jezaku.local/x.mp4",
                "pending", "pending", NOW.plusSeconds(900), NOW, NOW, 3_000L, "media_poster");
        repository.saveUpload(upload);
        assertEquals(upload, repository.findUploadById(uploadId));

        UploadRecord completed = upload.withCompletion(2_048L, "sha-done", NOW.plusSeconds(60));
        repository.saveUpload(completed);

        assertEquals(completed, repository.findUploadById(uploadId));
        assertNull(repository.findUploadById("upload_missing"));
    }

    @Test
    void moderationEventsKeepInsertionOrderPerMedia() {
        MediaRecord record = media(id("media"), "owner_a", List.of(), null, null, NOW);
        repository.saveMedia(record);
        MediaModerationEvent first = moderationEvent(record.mediaId(), "approved", "pending", "active", NOW);
        // The later event carries the earlier timestamp: order must follow insertion, not the clock.
        MediaModerationEvent second = moderationEvent(record.mediaId(), "rejected", "active", "rejected",
                NOW.minusSeconds(3_600));
        repository.saveModerationEvent(first);
        repository.saveModerationEvent(second);
        repository.saveModerationEvent(second);

        assertEquals(List.of(first, second), repository.findModerationEventsByMediaId(record.mediaId()));
        assertTrue(repository.findModerationEventsByMediaId("media_missing").isEmpty());
    }

    @Test
    void lifecycleSequencesAreIncreasingAndEventsAreReadAfterASequence() {
        long before = repository.latestLifecycleSequence();
        long a = repository.nextLifecycleSequence();
        long b = repository.nextLifecycleSequence();
        long c = repository.nextLifecycleSequence();
        assertTrue(a > before && b > a && c > b);
        assertEquals(c, repository.latestLifecycleSequence());

        String mediaId = id("media");
        MediaLifecycleEventRecord first = lifecycleEvent(a, mediaId, "created");
        MediaLifecycleEventRecord second = lifecycleEvent(b, mediaId, "moderated");
        MediaLifecycleEventRecord third = lifecycleEvent(c, mediaId, "deleted");
        // Saved out of order, read back in sequence order.
        repository.saveLifecycleEvent(third);
        repository.saveLifecycleEvent(first);
        repository.saveLifecycleEvent(second);
        repository.saveLifecycleEvent(second);

        assertEquals(List.of(second, third), repository.findLifecycleEventsAfter(a, 10));
        assertEquals(List.of(first), repository.findLifecycleEventsAfter(a - 1, 1));
        assertTrue(repository.findLifecycleEventsAfter(c, 10).isEmpty());
    }

    @Test
    void checkpointUpdatesInPlace() {
        String consumer = id("consumer");
        assertNull(syncOpsStore.findSyncCheckpoint(consumer));

        syncOpsStore.saveSyncCheckpoint(new MediaSyncCheckpointRecord(consumer, 4L, NOW));
        MediaSyncCheckpointRecord moved = new MediaSyncCheckpointRecord(consumer, 9L, NOW.plusSeconds(1));
        syncOpsStore.saveSyncCheckpoint(moved);

        assertEquals(moved, syncOpsStore.findSyncCheckpoint(consumer));
    }

    @Test
    void syncRunsAreListedNewestFirstPerConsumerAndConsumersAreUnioned() {
        String consumerA = id("consumer_a");
        String consumerB = id("consumer_b");
        MediaMemorySnapshotSyncRunRecord older = run(id("run"), consumerA, NOW.minusSeconds(60), null);
        MediaMemorySnapshotSyncRunRecord newer = run(id("run"), consumerA, NOW, "memory unreachable");
        MediaMemorySnapshotSyncRunRecord other = run(id("run"), consumerB, NOW.minusSeconds(30), null);
        syncOpsStore.saveMemorySnapshotSyncRun(older);
        syncOpsStore.saveMemorySnapshotSyncRun(newer);
        syncOpsStore.saveMemorySnapshotSyncRun(other);
        // A consumer that has only a checkpoint is listed too.
        String consumerC = id("consumer_c");
        syncOpsStore.saveSyncCheckpoint(new MediaSyncCheckpointRecord(consumerC, 1L, NOW));

        assertEquals(List.of(newer, older), syncOpsStore.findMemorySnapshotSyncRuns(consumerA, 10));
        assertEquals(List.of(newer), syncOpsStore.findMemorySnapshotSyncRuns(consumerA, 1));
        assertTrue(syncOpsStore.findMemorySnapshotSyncRuns(null, 1_000).containsAll(List.of(older, newer, other)));
        List<String> consumers = syncOpsStore.findMemorySnapshotSyncConsumerIds();
        assertTrue(consumers.containsAll(List.of(consumerA, consumerB, consumerC)));
        assertEquals(consumers.stream().sorted().toList(), consumers);
    }

    @Test
    void syncDispatchesRoundTripWithAndWithoutRecommendation() {
        MediaMemorySnapshotSyncDispatchRecord skipped = new MediaMemorySnapshotSyncDispatchRecord(
                id("dispatch"), false, "nothing_to_sync", null, null, null, null, null, null, null, null, null,
                1, 0, NOW.plusSeconds(50), NOW.plusSeconds(50));
        MediaMemorySnapshotSyncDispatchRecord ran = new MediaMemorySnapshotSyncDispatchRecord(
                id("dispatch"), true, null, "caught_up", "memory", "/media/sync/memory-snapshots", 12L, 50,
                "run_1", "memory", "synced", null, 3, 2, NOW.plusSeconds(60), NOW.plusSeconds(61));
        syncOpsStore.saveMemorySnapshotSyncDispatch(skipped);
        syncOpsStore.saveMemorySnapshotSyncDispatch(ran);

        List<MediaMemorySnapshotSyncDispatchRecord> latest = syncOpsStore.findMemorySnapshotSyncDispatches(2);
        assertEquals(List.of(ran, skipped), latest);
        assertFalse(latest.get(1).dispatched());
        assertNull(latest.get(1).recommendedAfterSequence());
        assertNull(latest.get(1).recommendedLimit());
    }

    private static MediaModerationEvent moderationEvent(String mediaId, String moderation, String previous,
            String next, Instant createdAt) {
        return new MediaModerationEvent(
                id("media_moderation"), mediaId, "reviewer_1", moderation, previous, next, "Checked.", createdAt);
    }

    private static MediaLifecycleEventRecord lifecycleEvent(long sequence, String mediaId, String action) {
        return new MediaLifecycleEventRecord(
                sequence, id("media_event"), action, mediaId, "owner_a", "active", "approved", "memory_photo",
                "https://cdn.jezaku.local/" + mediaId + ".jpg", true, true, NOW);
    }

    private static MediaMemorySnapshotSyncRunRecord run(String runId, String consumerId, Instant startedAt,
            String error) {
        return new MediaMemorySnapshotSyncRunRecord(
                runId, consumerId, 0L, 7L, false, 7, 5, error == null, error == null ? "synced" : "failed", error,
                startedAt, startedAt.plusMillis(250));
    }
}
