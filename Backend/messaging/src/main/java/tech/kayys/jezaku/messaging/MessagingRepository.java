package tech.kayys.jezaku.messaging;

import java.time.Instant;
import java.util.List;

/**
 * Storage for threads, messages, read state, activity and the delivery pipeline (outbox, fan-out envelopes, per-target
 * deliveries). Reads used by request handling are scoped (one user's threads, one thread's messages, counts), so a
 * database-backed store never has to hand whole tables to the service. The {@code findAll*} listings of the pipeline
 * tables are for tests and diagnostics only.
 */
interface MessagingRepository {
    void saveThread(ThreadRecord thread);

    ThreadRecord findThreadById(String threadId);

    /** Active threads the user takes part in, most recently updated first. */
    List<ThreadRecord> findActiveThreadsByParticipant(String userId);

    /** The active thread attached to the target (oldest first if several), or {@code null}. */
    ThreadRecord findActiveContextThread(String targetType, String targetId);

    void saveMessage(MessageRecord message);

    MessageRecord findMessageById(String messageId);

    /** Active (not deleted) messages of the thread, oldest first. */
    List<MessageRecord> findActiveMessagesByThread(String threadId);

    /** The newest active message of the thread, or {@code null}. */
    MessageRecord findLatestActiveMessage(String threadId);

    /** Active messages in the thread sent by someone else than {@code userId} after {@code after}. */
    int countUnreadMessages(String threadId, String userId, Instant after);

    void saveReadReceipt(String threadId, String userId, Instant lastReadAt);

    Instant findReadReceiptAt(String threadId, String userId);

    void saveMute(String threadId, String userId, boolean muted);

    boolean isMuted(String threadId, String userId);

    void saveActivity(MessagingActivityEvent activity);

    /** The thread's activity in the order it was recorded. */
    List<MessagingActivityEvent> findActivityByThreadId(String threadId);

    void saveOutboxEvent(MessagingOutboxEvent event);

    List<MessagingOutboxEvent> findOutboxEventsByStatus(String status);

    List<MessagingOutboxEvent> findDispatchableOutboxEvents(Instant now, int limit);

    int countOutboxEventsByStatus(String status);

    /** Diagnostics and tests only: reads the whole table. */
    List<MessagingOutboxEvent> findAllOutboxEvents();

    void saveFanoutEnvelope(MessagingFanoutEnvelope envelope);

    List<MessagingFanoutEnvelope> findDeliverableFanoutEnvelopes(Instant now, int limit);

    List<MessagingFanoutEnvelope> findFanoutEnvelopesByThreadId(String threadId);

    List<MessagingFanoutEnvelope> findFanoutEnvelopesByRecipient(String recipientUserId);

    /** Envelopes in the status, in retry order (next attempt, creation, recipient, id). */
    List<MessagingFanoutEnvelope> findFanoutEnvelopesByStatus(String status);

    int countFanoutEnvelopesByStatus(String status);

    /** Diagnostics and tests only: reads the whole table. */
    List<MessagingFanoutEnvelope> findAllFanoutEnvelopes();

    void saveFanoutTargetDelivery(MessagingFanoutTargetDelivery delivery);

    MessagingFanoutTargetDelivery findFanoutTargetDeliveryById(String deliveryId);

    List<MessagingFanoutTargetDelivery> findFanoutTargetDeliveriesByRecipient(String recipientUserId);

    List<MessagingFanoutTargetDelivery> findFanoutTargetDeliveriesByRecipientAndTarget(
            String recipientUserId,
            String deliveryTarget);

    List<MessagingFanoutTargetDelivery> findReadyRealtimeTargetDeliveries(String recipientUserId, int limit);

    int countFanoutTargetDeliveries(String deliveryTarget, String status);

    /** Diagnostics and tests only: reads the whole table. */
    List<MessagingFanoutTargetDelivery> findAllFanoutTargetDeliveries();
}
