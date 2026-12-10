package tech.kayys.jezaku.media;

import jakarta.ws.rs.BadRequestException;

import static tech.kayys.jezaku.validation.TextParams.optionalTextMaxLength;

/**
 * Stateless request-parameter rules for memory-snapshot sync: consumer ids,
 * sequence numbers, and the request timeout. Kept out of {@link MediaService}
 * so the validation can be unit-tested without Quarkus.
 */
final class MediaSyncParams {
    private static final int MAX_CONSUMER_ID_LENGTH = 80;
    private static final int DEFAULT_MEMORY_SYNC_TIMEOUT_SECONDS = 5;
    static final String DEFAULT_MEMORY_SYNC_CONSUMER_ID = "memory-snapshots";

    private MediaSyncParams() {
    }

    static int normalizeMemorySnapshotSyncTimeoutSeconds(int timeoutSeconds) {
        return timeoutSeconds <= 0 ? DEFAULT_MEMORY_SYNC_TIMEOUT_SECONDS : timeoutSeconds;
    }

    static long normalizeAfterSequence(Long value) {
        if (value == null) {
            return 0L;
        }
        if (value < 0L) {
            throw new BadRequestException("afterSequence must be greater than or equal to zero");
        }
        return value;
    }

    static String normalizeConsumerId(String value) {
        return optionalTextMaxLength(
                value,
                DEFAULT_MEMORY_SYNC_CONSUMER_ID,
                "consumerId",
                MAX_CONSUMER_ID_LENGTH);
    }

    static long normalizeCheckpointSequence(Long value) {
        if (value == null) {
            throw new BadRequestException("lastSequence is required");
        }
        if (value < 0L) {
            throw new BadRequestException("lastSequence must be greater than or equal to zero");
        }
        return value;
    }
}
