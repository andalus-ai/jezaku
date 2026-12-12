package tech.kayys.jezaku.memory;

import jakarta.ws.rs.BadRequestException;
import tech.kayys.jezaku.contract.MediaMemorySnapshotContracts.MemoryMediaSnapshotBatchItem;
import tech.kayys.jezaku.contract.MediaMemorySnapshotContracts.MemoryMediaSnapshotBatchRequest;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryMediaSnapshotUpdateRequest;

import java.util.List;
import java.util.Set;

import static tech.kayys.jezaku.taxonomy.JezakuWorkflowChoices.MEDIA_MODERATION_STATUSES;
import static tech.kayys.jezaku.validation.TextParams.requireChoice;
import static tech.kayys.jezaku.validation.TextParams.requireText;

/**
 * Request validation and de-duplication rules for media snapshots pushed by the
 * media service. Stateless so it can be unit-tested without Quarkus;
 * {@link MemoryService} applies the normalized snapshots to its repository.
 */
final class MemoryMediaSnapshotRules {
    static final int MAX_MEDIA_SNAPSHOT_BATCH = 100;
    private static final Set<String> MEDIA_STATUSES = Set.of("active", "rejected", "deleted");

    private MemoryMediaSnapshotRules() {
    }

    static String normalizeMediaStatus(MemoryMediaSnapshotUpdateRequest request) {
        if (request == null) {
            throw new BadRequestException("Request body is required");
        }
        return normalizeMediaStatus(request.mediaStatus());
    }

    static String normalizeModerationStatus(MemoryMediaSnapshotUpdateRequest request) {
        return normalizeModerationStatus(request.moderationStatus());
    }

    static String normalizeMediaStatus(String value) {
        return requireChoice(value, MEDIA_STATUSES, "mediaStatus");
    }

    static String normalizeModerationStatus(String value) {
        return requireChoice(value, MEDIA_MODERATION_STATUSES, "moderationStatus");
    }

    static List<MemoryMediaSnapshotBatchItem> normalizeBatchRequest(MemoryMediaSnapshotBatchRequest request) {
        if (request == null) {
            throw new BadRequestException("Request body is required");
        }
        if (request.snapshots() == null || request.snapshots().isEmpty()) {
            throw new BadRequestException("snapshots must not be empty");
        }
        if (request.snapshots().size() > MAX_MEDIA_SNAPSHOT_BATCH) {
            throw new BadRequestException("snapshots must contain at most " + MAX_MEDIA_SNAPSHOT_BATCH + " items");
        }
        return request.snapshots();
    }

    static NormalizedMediaSnapshot normalizeBatchItem(MemoryMediaSnapshotBatchItem item) {
        if (item == null) {
            throw new BadRequestException("snapshot item is required");
        }
        Long sequence = item.sequence();
        if (sequence != null && sequence < 0L) {
            throw new BadRequestException("sequence must be greater than or equal to zero");
        }
        return new NormalizedMediaSnapshot(
                requireText(item.mediaId(), "mediaId"),
                normalizeMediaStatus(item.mediaStatus()),
                normalizeModerationStatus(item.moderationStatus()),
                sequence);
    }

    static NormalizedMediaSnapshot latestSnapshot(
            NormalizedMediaSnapshot existing,
            NormalizedMediaSnapshot candidate) {
        if (existing.sequence() != null && candidate.sequence() != null) {
            return candidate.sequence() >= existing.sequence() ? candidate : existing;
        }
        return candidate;
    }

    record NormalizedMediaSnapshot(
            String mediaId,
            String mediaStatus,
            String moderationStatus,
            Long sequence) {
    }
}
