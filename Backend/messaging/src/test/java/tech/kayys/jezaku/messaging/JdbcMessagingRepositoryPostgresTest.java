package tech.kayys.jezaku.messaging;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.test.common.QuarkusTestResource;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.messaging.MessagingDtos.GeoPoint;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

/**
 * Exercises the PostgreSQL messaging store, its Flyway migrations and the store selection against a real database:
 * conversations, per-user queries, the delivery pipeline's retry state and the uniqueness rules, including concurrent
 * writers.
 */
@QuarkusTest
// Without restrictToAnnotatedClass the container's datasource settings would reach every @QuarkusTest in this
// module and defeat the datasource-free tests.
@QuarkusTestResource(value = PostgresMessagingTestResource.class, restrictToAnnotatedClass = true)
class JdbcMessagingRepositoryPostgresTest {
    // Postgres stores microseconds; whole seconds keep equality exact.
    private static final Instant NOW = Instant.now().truncatedTo(ChronoUnit.SECONDS);

    @Inject
    MessagingRepository repository;

    @Inject
    JdbcMessagingRepository jdbcRepository;

    @Inject
    MessagingService service;

    private static String id(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    private ThreadRecord thread(String threadId, List<String> participants, Instant at) {
        return new ThreadRecord(threadId, "direct", "", "", "Thread " + threadId, participants, "active", at, at);
    }

    private MessageRecord message(String messageId, String threadId, String sender, Instant at, GeoPoint position) {
        return new MessageRecord(messageId, threadId, sender, "Body of " + messageId, List.of("media_1", "media_2"),
                position, "active", at, at);
    }

    private MessagingOutboxEvent outbox(String outboxId, String threadId, String status, Instant nextAttemptAt) {
        return new MessagingOutboxEvent(outboxId, "messaging_thread", threadId, MessagingSchema.EVENT_MESSAGE_SENT,
                Map.of("threadId", threadId), status, 0, NOW, nextAttemptAt, null, NOW, "");
    }

    private MessagingFanoutEnvelope envelope(String envelopeId, String outboxId, String threadId, String recipient) {
        return new MessagingFanoutEnvelope(envelopeId, outboxId, threadId, recipient,
                MessagingSchema.EVENT_MESSAGE_SENT,
                List.of(MessagingSchema.FANOUT_TARGET_REALTIME, MessagingSchema.FANOUT_TARGET_NOTIFICATION),
                Map.of("threadId", threadId), MessagingSchema.FANOUT_STATUS_QUEUED, 0, NOW, NOW, null, NOW, "");
    }

    private MessagingFanoutTargetDelivery delivery(String deliveryId, MessagingFanoutEnvelope envelope, String target) {
        return new MessagingFanoutTargetDelivery(deliveryId, envelope.envelopeId(), envelope.threadId(),
                envelope.recipientUserId(), target, envelope.eventType(), Map.of("envelopeId", envelope.envelopeId()),
                MessagingSchema.FANOUT_TARGET_DELIVERY_STATUS_READY, NOW, null, NOW);
    }

    @Test
    void storeIsTheDatabaseStoreAndNoDemoConversationsAreServed() {
        // The injected store is a client proxy, so only behaviour tells the stores apart: a row written through it
        // must be visible to the JDBC store, which an in-memory store would not satisfy.
        String threadId = id("thread_probe");
        String user = id("user_probe");
        repository.saveThread(thread(threadId, List.of(user, id("user_other")), NOW));
        assertEquals(threadId, jdbcRepository.findThreadById(threadId).threadId());

        // With a database the invented demo conversations are not loaded: a new user has none.
        assertEquals(1, repository.findActiveThreadsByParticipant(user).size());
        assertTrue(repository.findActiveThreadsByParticipant(id("user_new")).isEmpty());
    }

    @Test
    void threadsAndMessagesRoundTripWithParticipantsMediaAndPosition() {
        String threadId = id("thread");
        String a = id("user_a");
        String b = id("user_b");
        ThreadRecord thread = thread(threadId, List.of(a, b), NOW);
        repository.saveThread(thread);
        String withPosition = id("message");
        String withoutPosition = id("message");
        MessageRecord located = message(withPosition, threadId, a, NOW.plusSeconds(1),
                new GeoPoint(-6.890620, 107.610790, 742.5));
        MessageRecord flat = message(withoutPosition, threadId, b, NOW.plusSeconds(2), null);
        MessageRecord noAltitude = message(id("message"), threadId, b, NOW.plusSeconds(3),
                new GeoPoint(-6.9, 107.6, null));
        repository.saveMessage(located);
        repository.saveMessage(flat);
        repository.saveMessage(noAltitude);

        assertEquals(thread, repository.findThreadById(threadId));
        assertEquals(located, repository.findMessageById(withPosition));
        assertEquals(flat, repository.findMessageById(withoutPosition));
        assertEquals(noAltitude, repository.findMessageById(noAltitude.messageId()));
        assertEquals(List.of(located, flat, noAltitude), repository.findActiveMessagesByThread(threadId));
        assertEquals(noAltitude, repository.findLatestActiveMessage(threadId));
        assertNull(repository.findThreadById(id("thread_missing")));
        assertNull(repository.findMessageById(id("message_missing")));
    }

    @Test
    void savingAThreadAgainUpdatesTitleParticipantsStatusAndTimeButNotCreation() {
        String threadId = id("thread");
        String a = id("user_a");
        String b = id("user_b");
        repository.saveThread(thread(threadId, List.of(a), NOW));

        repository.saveThread(new ThreadRecord(threadId, "direct", "", "", "Renamed", List.of(a, b), "archived",
                NOW.plusSeconds(60), NOW.plusSeconds(60)));

        ThreadRecord stored = repository.findThreadById(threadId);
        assertEquals("Renamed", stored.title());
        assertEquals(List.of(a, b), stored.participantIds());
        assertEquals("archived", stored.status());
        assertEquals(NOW, stored.createdAt());
        assertEquals(NOW.plusSeconds(60), stored.updatedAt());
        // Archived threads drop out of the user's list.
        assertTrue(repository.findActiveThreadsByParticipant(a).isEmpty());
    }

    @Test
    void userThreadsAreScopedToParticipantsActiveOnlyAndNewestFirst() {
        String user = id("user");
        String other = id("user_other");
        String oldest = id("thread");
        String newest = id("thread");
        String archived = id("thread");
        String notMine = id("thread");
        repository.saveThread(thread(oldest, List.of(user, other), NOW));
        repository.saveThread(thread(newest, List.of(user), NOW.plusSeconds(100)));
        repository.saveThread(new ThreadRecord(archived, "group", "", "", "Archived", List.of(user), "archived", NOW,
                NOW));
        repository.saveThread(thread(notMine, List.of(other), NOW.plusSeconds(200)));

        List<ThreadRecord> threads = repository.findActiveThreadsByParticipant(user);

        assertEquals(List.of(newest, oldest), threads.stream().map(ThreadRecord::threadId).toList());
        // A participant id that is a prefix or substring of another does not match.
        assertTrue(repository.findActiveThreadsByParticipant(user.substring(0, user.length() - 2)).isEmpty());
    }

    @Test
    void contextThreadIsTheOldestActiveThreadOfTheTarget() {
        String target = id("place");
        String older = id("thread");
        String newer = id("thread");
        String archived = id("thread");
        repository.saveThread(new ThreadRecord(newer, "place", "place", target, "Newer", List.of("u1"), "active",
                NOW.plusSeconds(10), NOW.plusSeconds(10)));
        repository.saveThread(new ThreadRecord(older, "place", "place", target, "Older", List.of("u1"), "active",
                NOW, NOW));
        repository.saveThread(new ThreadRecord(archived, "place", "place", target, "Gone", List.of("u1"), "archived",
                NOW.minusSeconds(10), NOW.minusSeconds(10)));

        assertEquals(older, repository.findActiveContextThread("place", target).threadId());
        assertNull(repository.findActiveContextThread("place", id("place_missing")));
        assertNull(repository.findActiveContextThread("event", target));
    }

    @Test
    void deletedMessagesAreHiddenAndUnreadCountsOnlyOthersMessagesAfterTheReadTime() {
        String threadId = id("thread");
        String reader = id("user_reader");
        String sender = id("user_sender");
        repository.saveThread(thread(threadId, List.of(reader, sender), NOW));
        MessageRecord before = message(id("message"), threadId, sender, NOW.plusSeconds(1), null);
        MessageRecord after1 = message(id("message"), threadId, sender, NOW.plusSeconds(11), null);
        MessageRecord after2 = message(id("message"), threadId, sender, NOW.plusSeconds(12), null);
        MessageRecord own = message(id("message"), threadId, reader, NOW.plusSeconds(13), null);
        MessageRecord removed = message(id("message"), threadId, sender, NOW.plusSeconds(14), null);
        for (MessageRecord record : List.of(before, after1, after2, own, removed)) {
            repository.saveMessage(record);
        }
        repository.saveMessage(removed.withStatus("deleted", NOW.plusSeconds(20)));

        Instant readAt = NOW.plusSeconds(10);
        assertEquals(2, repository.countUnreadMessages(threadId, reader, readAt));
        assertEquals(3, repository.countUnreadMessages(threadId, reader, NOW));
        assertEquals(List.of(before, after1, after2, own), repository.findActiveMessagesByThread(threadId));
        assertEquals(own, repository.findLatestActiveMessage(threadId));
        // Deleting keeps the row, only hides it.
        assertEquals("deleted", repository.findMessageById(removed.messageId()).status());
        assertNull(repository.findLatestActiveMessage(id("thread_empty")));
    }

    @Test
    void readReceiptsAreOverwrittenAndMutesToggle() {
        String threadId = id("thread");
        String user = id("user");
        repository.saveThread(thread(threadId, List.of(user), NOW));

        assertNull(repository.findReadReceiptAt(threadId, user));
        assertFalse(repository.isMuted(threadId, user));

        repository.saveReadReceipt(threadId, user, NOW.plusSeconds(5));
        repository.saveReadReceipt(threadId, user, NOW.plusSeconds(9));
        repository.saveMute(threadId, user, true);

        assertEquals(NOW.plusSeconds(9), repository.findReadReceiptAt(threadId, user));
        assertTrue(repository.isMuted(threadId, user));
        repository.saveMute(threadId, user, false);
        assertFalse(repository.isMuted(threadId, user));
    }

    @Test
    void activityIsReadBackInTheOrderItWasRecordedEvenWithEqualTimestamps() {
        String threadId = id("thread");
        String user = id("user");
        repository.saveThread(thread(threadId, List.of(user), NOW));
        List<MessagingActivityEvent> recorded = new ArrayList<>();
        // Same timestamp and descending ids: only the recorded order can explain the result.
        for (int i = 5; i >= 1; i--) {
            MessagingActivityEvent activity = new MessagingActivityEvent("activity_" + threadId + "_" + i, threadId,
                    user, "message_sent", "message_" + i, "Message sent", NOW);
            recorded.add(activity);
            repository.saveActivity(activity);
        }

        assertEquals(recorded, repository.findActivityByThreadId(threadId));
        assertTrue(repository.findActivityByThreadId(id("thread_none")).isEmpty());
    }

    @Test
    void outboxStateIsUpdatedAndDispatchableEventsAreScheduledOrderedAndLimited() {
        String threadId = id("thread");
        repository.saveThread(thread(threadId, List.of("u1"), NOW));
        String due = id("outbox");
        String dueFailed = id("outbox");
        String future = id("outbox");
        String done = id("outbox");
        repository.saveOutboxEvent(outbox(due, threadId, MessagingSchema.OUTBOX_STATUS_PENDING, NOW));
        repository.saveOutboxEvent(outbox(dueFailed, threadId, MessagingSchema.OUTBOX_STATUS_FAILED,
                NOW.minusSeconds(10)));
        repository.saveOutboxEvent(outbox(future, threadId, MessagingSchema.OUTBOX_STATUS_PENDING,
                NOW.plusSeconds(600)));
        repository.saveOutboxEvent(outbox(done, threadId, MessagingSchema.OUTBOX_STATUS_PENDING, NOW));

        MessagingOutboxEvent dispatched = repository.findOutboxEventsByStatus("pending").stream()
                .filter(event -> event.outboxId().equals(done)).findFirst().orElseThrow()
                .markDispatched(NOW.plusSeconds(1));
        repository.saveOutboxEvent(dispatched);

        List<String> dispatchable = repository.findDispatchableOutboxEvents(NOW.plusSeconds(5), 100).stream()
                .map(MessagingOutboxEvent::outboxId)
                .filter(outboxId -> List.of(due, dueFailed, future, done).contains(outboxId))
                .toList();
        assertEquals(List.of(dueFailed, due), dispatchable);
        assertEquals(1, repository.findDispatchableOutboxEvents(NOW.plusSeconds(5), 1).size());
        assertTrue(repository.findDispatchableOutboxEvents(NOW, 0).isEmpty());

        MessagingOutboxEvent stored = repository.findOutboxEventsByStatus("dispatched").stream()
                .filter(event -> event.outboxId().equals(done)).findFirst().orElseThrow();
        assertEquals(dispatched, stored);
        assertEquals(NOW.plusSeconds(1), stored.processedAt());

        MessagingOutboxEvent failed = repository.findOutboxEventsByStatus("pending").stream()
                .filter(event -> event.outboxId().equals(due)).findFirst().orElseThrow()
                .markFailed(NOW.plusSeconds(2), NOW.plusSeconds(32), "sink unavailable");
        repository.saveOutboxEvent(failed);
        MessagingOutboxEvent afterFailure = repository.findAllOutboxEvents().stream()
                .filter(event -> event.outboxId().equals(due)).findFirst().orElseThrow();
        assertEquals(failed, afterFailure);
        assertEquals(1, afterFailure.attempts());
        assertTrue(repository.countOutboxEventsByStatus("failed") >= 2);
    }

    @Test
    void fanoutEnvelopesKeepOneRowPerOutboxEventAndRecipientAndTrackRetryState() {
        String threadId = id("thread");
        repository.saveThread(thread(threadId, List.of("u1", "u2"), NOW));
        String outboxId = id("outbox");
        repository.saveOutboxEvent(outbox(outboxId, threadId, MessagingSchema.OUTBOX_STATUS_DISPATCHED, NOW));
        String recipient = id("user_r");
        MessagingFanoutEnvelope first = envelope(id("envelope"), outboxId, threadId, recipient);
        MessagingFanoutEnvelope duplicate = envelope(id("envelope"), outboxId, threadId, recipient);
        MessagingFanoutEnvelope other = envelope(id("envelope"), outboxId, threadId, id("user_other"));

        repository.saveFanoutEnvelope(first);
        // Same outbox event to the same recipient again: the first envelope stays, nothing is stored twice.
        repository.saveFanoutEnvelope(duplicate);
        repository.saveFanoutEnvelope(other);

        assertEquals(List.of(first), repository.findFanoutEnvelopesByRecipient(recipient));
        assertEquals(2, repository.findFanoutEnvelopesByThreadId(threadId).size());
        assertEquals(first, repository.findFanoutEnvelopesByRecipient(recipient).get(0));

        MessagingFanoutEnvelope failed = first.markFailed(NOW.plusSeconds(3), NOW.plusSeconds(33), "timeout");
        repository.saveFanoutEnvelope(failed);
        assertEquals(List.of(failed), repository.findFanoutEnvelopesByRecipient(recipient));
        assertEquals(List.of(failed), repository.findFanoutEnvelopesByStatus("failed").stream()
                .filter(envelope -> envelope.threadId().equals(threadId)).toList());
        assertTrue(repository.findDeliverableFanoutEnvelopes(NOW.plusSeconds(10), 100).stream()
                .noneMatch(envelope -> envelope.envelopeId().equals(failed.envelopeId())));
        assertTrue(repository.findDeliverableFanoutEnvelopes(NOW.plusSeconds(40), 100).stream()
                .anyMatch(envelope -> envelope.envelopeId().equals(failed.envelopeId())));

        MessagingFanoutEnvelope delivered = failed.markDelivered(NOW.plusSeconds(41));
        repository.saveFanoutEnvelope(delivered);
        assertEquals(List.of(delivered), repository.findFanoutEnvelopesByRecipient(recipient));
        assertTrue(repository.countFanoutEnvelopesByStatus("delivered") >= 1);
    }

    @Test
    void acknowledgedTargetDeliveriesAreNeverSetBackToReady() {
        String threadId = id("thread");
        repository.saveThread(thread(threadId, List.of("u1", "u2"), NOW));
        String outboxId = id("outbox");
        repository.saveOutboxEvent(outbox(outboxId, threadId, MessagingSchema.OUTBOX_STATUS_DISPATCHED, NOW));
        String recipient = id("user_r");
        MessagingFanoutEnvelope envelope = envelope(id("envelope"), outboxId, threadId, recipient);
        repository.saveFanoutEnvelope(envelope);
        MessagingFanoutTargetDelivery realtime = delivery(id("delivery"), envelope,
                MessagingSchema.FANOUT_TARGET_REALTIME);
        MessagingFanoutTargetDelivery notification = delivery(id("delivery"), envelope,
                MessagingSchema.FANOUT_TARGET_NOTIFICATION);
        repository.saveFanoutTargetDelivery(realtime);
        repository.saveFanoutTargetDelivery(notification);

        assertEquals(List.of(realtime), repository.findReadyRealtimeTargetDeliveries(recipient, 10));
        assertEquals(List.of(notification), repository.findFanoutTargetDeliveriesByRecipientAndTarget(recipient,
                MessagingSchema.FANOUT_TARGET_NOTIFICATION));
        assertEquals(2, repository.findFanoutTargetDeliveriesByRecipient(recipient).size());

        MessagingFanoutTargetDelivery acknowledged = realtime.markAcknowledged(NOW.plusSeconds(5));
        repository.saveFanoutTargetDelivery(acknowledged);
        // A late retry that still says "ready" must not undo the acknowledgement.
        repository.saveFanoutTargetDelivery(realtime);

        assertEquals(acknowledged, repository.findFanoutTargetDeliveryById(realtime.deliveryId()));
        assertTrue(repository.findReadyRealtimeTargetDeliveries(recipient, 10).isEmpty());
        assertTrue(repository.countFanoutTargetDeliveries(MessagingSchema.FANOUT_TARGET_REALTIME,
                MessagingSchema.FANOUT_TARGET_DELIVERY_STATUS_ACKNOWLEDGED) >= 1);
        assertNull(repository.findFanoutTargetDeliveryById(id("delivery_missing")));
        assertTrue(repository.findReadyRealtimeTargetDeliveries(recipient, 0).isEmpty());
    }

    @Test
    void concurrentSavesOfTheSameEnvelopeAndRecipientStoreOneRow() throws Exception {
        String threadId = id("thread");
        repository.saveThread(thread(threadId, List.of("u1", "u2"), NOW));
        String outboxId = id("outbox");
        repository.saveOutboxEvent(outbox(outboxId, threadId, MessagingSchema.OUTBOX_STATUS_DISPATCHED, NOW));
        String recipient = id("user_r");
        int threads = 8;
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        CountDownLatch start = new CountDownLatch(1);
        List<Future<?>> futures = new ArrayList<>();
        for (int i = 0; i < threads; i++) {
            MessagingFanoutEnvelope candidate = envelope(id("envelope"), outboxId, threadId, recipient);
            futures.add(pool.submit(() -> {
                start.await();
                repository.saveFanoutEnvelope(candidate);
                return null;
            }));
        }
        start.countDown();
        for (Future<?> future : futures) {
            future.get();
        }
        pool.shutdown();

        assertEquals(1, repository.findFanoutEnvelopesByRecipient(recipient).size());
    }

    @Test
    void concurrentMessagesToOneThreadAllLandInOrder() throws Exception {
        String threadId = id("thread");
        String sender = id("user_s");
        repository.saveThread(thread(threadId, List.of(sender, id("user_o")), NOW));
        int threads = 8;
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        CountDownLatch start = new CountDownLatch(1);
        List<Future<?>> futures = new ArrayList<>();
        for (int i = 0; i < threads; i++) {
            MessageRecord candidate = message(id("message"), threadId, sender, NOW.plusSeconds(i + 1), null);
            futures.add(pool.submit(() -> {
                start.await();
                repository.saveMessage(candidate);
                return null;
            }));
        }
        start.countDown();
        for (Future<?> future : futures) {
            future.get();
        }
        pool.shutdown();

        List<MessageRecord> stored = repository.findActiveMessagesByThread(threadId);
        assertEquals(threads, stored.size());
        assertEquals(stored.stream().sorted(java.util.Comparator.comparing(MessageRecord::createdAt)).toList(),
                stored);
    }
}
