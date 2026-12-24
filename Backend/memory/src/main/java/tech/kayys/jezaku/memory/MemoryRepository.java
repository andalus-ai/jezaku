package tech.kayys.jezaku.memory;

import tech.kayys.jezaku.geo.GeoBounds;

import java.util.List;

public interface MemoryRepository {
    void save(MemoryRecord memory);

    MemoryRecord findById(String id);

    List<MemoryRecord> findAll();

    /** Memories whose position lies inside {@code bounds}; a superset filter that callers refine by distance. */
    List<MemoryRecord> findWithin(GeoBounds bounds);

    List<MemoryRecord> findByOwner(String ownerId);

    List<MemoryRecord> findByMediaId(String mediaId);

    void saveAnchorHistory(MemoryAnchorHistoryRecord event);

    List<MemoryAnchorHistoryRecord> anchorHistory(String memoryId);

    MemoryMediaSnapshotProgressRecord saveMediaSnapshotProgress(MemoryMediaSnapshotProgressRecord progress);

    MemoryMediaSnapshotProgressRecord findMediaSnapshotProgress(String mediaId);

    boolean deleteById(String id);
}
