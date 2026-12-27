package tech.kayys.jezaku.memory;

import tech.kayys.jezaku.geo.GeoBounds;

import java.time.Instant;
import java.util.List;

public interface MemoryRepository {
    void save(MemoryRecord memory);

    MemoryRecord findById(String id);

    List<MemoryRecord> findAll();

    /** Memories whose position lies inside {@code bounds}; a superset filter that callers refine by distance. */
    List<MemoryRecord> findWithin(GeoBounds bounds);

    /**
     * Up to {@code limit} memories in global feed order (newest capture first, ties: larger id first) that come
     * strictly after the keyset position {@code (afterCapturedAt, afterId)}; both null starts at the newest. No
     * visibility rule is applied here: the caller filters the candidates for the viewer.
     */
    default List<MemoryRecord> findFeedBatch(Instant afterCapturedAt, String afterId, int limit) {
        return MemoryFeedCursor.batch(findAll(), afterCapturedAt, afterId, limit);
    }

    List<MemoryRecord> findByOwner(String ownerId);

    List<MemoryRecord> findByMediaId(String mediaId);

    void saveAnchorHistory(MemoryAnchorHistoryRecord event);

    List<MemoryAnchorHistoryRecord> anchorHistory(String memoryId);

    MemoryMediaSnapshotProgressRecord saveMediaSnapshotProgress(MemoryMediaSnapshotProgressRecord progress);

    MemoryMediaSnapshotProgressRecord findMediaSnapshotProgress(String mediaId);

    boolean deleteById(String id);
}
