package tech.kayys.jezaku.memory;

import jakarta.ws.rs.BadRequestException;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.contract.MediaMemorySnapshotContracts.MemoryMediaSnapshotBatchItem;
import tech.kayys.jezaku.contract.MediaMemorySnapshotContracts.MemoryMediaSnapshotBatchRequest;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryMediaSnapshotUpdateRequest;
import tech.kayys.jezaku.memory.MemoryMediaSnapshotRules.NormalizedMediaSnapshot;

import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;

class MemoryMediaSnapshotRulesTest {
    @Test
    void mediaStatusIsTrimmedLowercasedAndRestrictedToKnownStatuses() {
        assertEquals("active", MemoryMediaSnapshotRules.normalizeMediaStatus("  Active "));
        assertEquals("deleted", MemoryMediaSnapshotRules.normalizeMediaStatus("DELETED"));
        assertEquals("mediaStatus is required", message(() -> MemoryMediaSnapshotRules.normalizeMediaStatus(" ")));
        assertEquals(
                "mediaStatus is not supported",
                message(() -> MemoryMediaSnapshotRules.normalizeMediaStatus("pending")));
    }

    @Test
    void moderationStatusIsRestrictedToKnownStatuses() {
        assertEquals("approved", MemoryMediaSnapshotRules.normalizeModerationStatus("Approved"));
        assertEquals(
                "moderationStatus is not supported",
                message(() -> MemoryMediaSnapshotRules.normalizeModerationStatus("flagged")));
    }

    @Test
    void updateRequestMustHaveABodyAndBothStatuses() {
        assertEquals(
                "Request body is required",
                message(() -> MemoryMediaSnapshotRules.normalizeMediaStatus((MemoryMediaSnapshotUpdateRequest) null)));
        MemoryMediaSnapshotUpdateRequest request = new MemoryMediaSnapshotUpdateRequest("Active", "Pending");
        assertEquals("active", MemoryMediaSnapshotRules.normalizeMediaStatus(request));
        assertEquals("pending", MemoryMediaSnapshotRules.normalizeModerationStatus(request));
    }

    @Test
    void batchRequestNeedsBetweenOneAndTheMaximumItems() {
        assertEquals("Request body is required", message(() -> MemoryMediaSnapshotRules.normalizeBatchRequest(null)));
        assertEquals(
                "snapshots must not be empty",
                message(() -> MemoryMediaSnapshotRules.normalizeBatchRequest(
                        new MemoryMediaSnapshotBatchRequest(null))));
        assertEquals(
                "snapshots must not be empty",
                message(() -> MemoryMediaSnapshotRules.normalizeBatchRequest(
                        new MemoryMediaSnapshotBatchRequest(List.of()))));

        List<MemoryMediaSnapshotBatchItem> max = items(MemoryMediaSnapshotRules.MAX_MEDIA_SNAPSHOT_BATCH);
        assertSame(max, MemoryMediaSnapshotRules.normalizeBatchRequest(new MemoryMediaSnapshotBatchRequest(max)));

        List<MemoryMediaSnapshotBatchItem> tooMany = items(MemoryMediaSnapshotRules.MAX_MEDIA_SNAPSHOT_BATCH + 1);
        assertEquals(
                "snapshots must contain at most 100 items",
                message(() -> MemoryMediaSnapshotRules.normalizeBatchRequest(
                        new MemoryMediaSnapshotBatchRequest(tooMany))));
    }

    @Test
    void batchItemIsNormalized() {
        NormalizedMediaSnapshot snapshot = MemoryMediaSnapshotRules.normalizeBatchItem(
                new MemoryMediaSnapshotBatchItem(" media_1 ", "Active", "Approved", 5L, "evt", "approved"));

        assertEquals("media_1", snapshot.mediaId());
        assertEquals("active", snapshot.mediaStatus());
        assertEquals("approved", snapshot.moderationStatus());
        assertEquals(Long.valueOf(5L), snapshot.sequence());
    }

    @Test
    void batchItemWithoutSequenceIsAllowed() {
        NormalizedMediaSnapshot snapshot = MemoryMediaSnapshotRules.normalizeBatchItem(
                new MemoryMediaSnapshotBatchItem("media_1", "active", "pending", null, null, null));
        assertNull(snapshot.sequence());
    }

    @Test
    void batchItemRejectsBadInput() {
        assertEquals(
                "snapshot item is required",
                message(() -> MemoryMediaSnapshotRules.normalizeBatchItem(null)));
        assertEquals(
                "sequence must be greater than or equal to zero",
                message(() -> MemoryMediaSnapshotRules.normalizeBatchItem(
                        new MemoryMediaSnapshotBatchItem("media_1", "active", "pending", -1L, null, null))));
        assertEquals(
                "mediaId is required",
                message(() -> MemoryMediaSnapshotRules.normalizeBatchItem(
                        new MemoryMediaSnapshotBatchItem(" ", "active", "pending", 1L, null, null))));
    }

    @Test
    void latestSnapshotPrefersTheHigherSequenceAndTheCandidateOtherwise() {
        NormalizedMediaSnapshot old = snapshot(3L);
        NormalizedMediaSnapshot newer = snapshot(4L);
        NormalizedMediaSnapshot same = snapshot(3L);
        NormalizedMediaSnapshot unsequenced = snapshot(null);

        assertSame(newer, MemoryMediaSnapshotRules.latestSnapshot(old, newer));
        assertSame(newer, MemoryMediaSnapshotRules.latestSnapshot(newer, old));
        assertSame(same, MemoryMediaSnapshotRules.latestSnapshot(old, same));
        assertSame(unsequenced, MemoryMediaSnapshotRules.latestSnapshot(old, unsequenced));
        assertSame(newer, MemoryMediaSnapshotRules.latestSnapshot(unsequenced, newer));
    }

    private static NormalizedMediaSnapshot snapshot(Long sequence) {
        return new NormalizedMediaSnapshot("media_1", "active", "approved", sequence);
    }

    private static List<MemoryMediaSnapshotBatchItem> items(int count) {
        List<MemoryMediaSnapshotBatchItem> items = new ArrayList<>();
        for (int i = 0; i < count; i++) {
            items.add(new MemoryMediaSnapshotBatchItem("media_" + i, "active", "approved", (long) i, null, null));
        }
        return items;
    }

    private static String message(Runnable action) {
        BadRequestException error = assertThrows(BadRequestException.class, action::run);
        return error.getMessage();
    }
}
