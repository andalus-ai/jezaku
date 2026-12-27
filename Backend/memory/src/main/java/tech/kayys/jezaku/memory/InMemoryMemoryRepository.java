package tech.kayys.jezaku.memory;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Typed;
import tech.kayys.jezaku.geo.GeoBounds;

import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.ConcurrentHashMap;

@ApplicationScoped
@Typed(InMemoryMemoryRepository.class)
public class InMemoryMemoryRepository implements MemoryRepository {
    private final Map<String, MemoryRecord> memories = new ConcurrentHashMap<>();
    private final Map<String, CopyOnWriteArrayList<MemoryAnchorHistoryRecord>> anchorHistory =
            new ConcurrentHashMap<>();
    private final Map<String, MemoryMediaSnapshotProgressRecord> mediaSnapshotProgress = new ConcurrentHashMap<>();

    @Override
    public void save(MemoryRecord memory) {
        memories.put(memory.id(), memory);
    }

    @Override
    public MemoryRecord findById(String id) {
        return memories.get(id);
    }

    @Override
    public List<MemoryRecord> findAll() {
        return List.copyOf(memories.values());
    }

    @Override
    public List<MemoryRecord> findFeedBatch(Instant afterCapturedAt, String afterId, int limit) {
        return MemoryFeedCursor.batch(memories.values(), afterCapturedAt, afterId, limit);
    }

    @Override
    public List<MemoryRecord> findWithin(GeoBounds bounds) {
        return memories.values().stream()
                .filter(memory -> bounds.contains(memory.position().latitude(), memory.position().longitude()))
                .toList();
    }

    @Override
    public List<MemoryRecord> findByOwner(String ownerId) {
        return memories.values().stream().filter(memory -> memory.ownerId().equals(ownerId)).toList();
    }

    @Override
    public List<MemoryRecord> findByMediaId(String mediaId) {
        return memories.values().stream().filter(memory -> mediaId.equals(memory.mediaId())).toList();
    }

    @Override
    public boolean saveAnchorHistory(MemoryAnchorHistoryRecord event) {
        CopyOnWriteArrayList<MemoryAnchorHistoryRecord> events =
                anchorHistory.computeIfAbsent(event.memoryId(), ignored -> new CopyOnWriteArrayList<>());
        synchronized (events) {
            boolean taken = events.stream().anyMatch(existing ->
                    existing.revision() == event.revision() || existing.eventId().equals(event.eventId()));
            if (taken) {
                return false;
            }
            events.add(event);
            return true;
        }
    }

    @Override
    public List<MemoryAnchorHistoryRecord> anchorHistory(String memoryId) {
        return anchorHistory.getOrDefault(memoryId, new CopyOnWriteArrayList<>()).stream()
                .sorted(Comparator.comparingInt(MemoryAnchorHistoryRecord::revision))
                .toList();
    }

    @Override
    public MemoryMediaSnapshotProgressRecord saveMediaSnapshotProgress(MemoryMediaSnapshotProgressRecord progress) {
        mediaSnapshotProgress.put(progress.mediaId(), progress);
        return progress;
    }

    @Override
    public MemoryMediaSnapshotProgressRecord findMediaSnapshotProgress(String mediaId) {
        return mediaSnapshotProgress.get(mediaId);
    }

    @Override
    public boolean deleteById(String id) {
        boolean removed = memories.remove(id) != null;
        if (removed) {
            anchorHistory.remove(id);
        }
        return removed;
    }
}
