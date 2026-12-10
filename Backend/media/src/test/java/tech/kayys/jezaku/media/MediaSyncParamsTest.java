package tech.kayys.jezaku.media;

import jakarta.ws.rs.BadRequestException;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

class MediaSyncParamsTest {
    @Test
    void afterSequenceDefaultsToZeroAndRejectsNegatives() {
        assertEquals(0L, MediaSyncParams.normalizeAfterSequence(null));
        assertEquals(0L, MediaSyncParams.normalizeAfterSequence(0L));
        assertEquals(42L, MediaSyncParams.normalizeAfterSequence(42L));
        BadRequestException error = assertThrows(
                BadRequestException.class,
                () -> MediaSyncParams.normalizeAfterSequence(-1L));
        assertEquals("afterSequence must be greater than or equal to zero", error.getMessage());
    }

    @Test
    void checkpointSequenceIsRequiredAndNonNegative() {
        assertEquals(0L, MediaSyncParams.normalizeCheckpointSequence(0L));
        assertEquals(7L, MediaSyncParams.normalizeCheckpointSequence(7L));
        assertEquals(
                "lastSequence is required",
                assertThrows(
                        BadRequestException.class,
                        () -> MediaSyncParams.normalizeCheckpointSequence(null)).getMessage());
        assertEquals(
                "lastSequence must be greater than or equal to zero",
                assertThrows(
                        BadRequestException.class,
                        () -> MediaSyncParams.normalizeCheckpointSequence(-5L)).getMessage());
    }

    @Test
    void consumerIdDefaultsTrimsAndIsLengthBounded() {
        assertEquals("memory-snapshots", MediaSyncParams.normalizeConsumerId(null));
        assertEquals("memory-snapshots", MediaSyncParams.normalizeConsumerId("   "));
        assertEquals("worker-1", MediaSyncParams.normalizeConsumerId("  worker-1 "));
        assertEquals("a".repeat(80), MediaSyncParams.normalizeConsumerId("a".repeat(80)));
        assertThrows(
                BadRequestException.class,
                () -> MediaSyncParams.normalizeConsumerId("a".repeat(81)));
    }

    @Test
    void timeoutFallsBackToTheDefaultWhenNotPositive() {
        assertEquals(5, MediaSyncParams.normalizeMemorySnapshotSyncTimeoutSeconds(0));
        assertEquals(5, MediaSyncParams.normalizeMemorySnapshotSyncTimeoutSeconds(-3));
        assertEquals(12, MediaSyncParams.normalizeMemorySnapshotSyncTimeoutSeconds(12));
    }
}
