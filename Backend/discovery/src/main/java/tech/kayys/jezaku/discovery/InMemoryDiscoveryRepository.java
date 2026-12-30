package tech.kayys.jezaku.discovery;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Typed;

import java.time.Instant;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@ApplicationScoped
@Typed(InMemoryDiscoveryRepository.class)
public class InMemoryDiscoveryRepository implements DiscoveryRepository {
    private final Map<String, FeedbackRecord> feedback = new ConcurrentHashMap<>();

    @Override
    public FeedbackRecord upsertFeedback(String userId, String targetType, String targetId, String action,
            Instant now) {
        return feedback.merge(key(userId, targetType, targetId),
                new FeedbackRecord(userId, targetType, targetId, action, now, now),
                (existing, added) -> new FeedbackRecord(userId, targetType, targetId, action,
                        existing.createdAt(), now));
    }

    @Override
    public FeedbackRecord findFeedback(String userId, String targetType, String targetId) {
        return feedback.get(key(userId, targetType, targetId));
    }

    @Override
    public Map<String, String> findActionsByUser(String userId) {
        Map<String, String> actions = new HashMap<>();
        feedback.values().stream()
                .filter(record -> record.userId().equals(userId))
                .forEach(record -> actions.put(
                        DiscoveryRepository.actionKey(record.targetType(), record.targetId()), record.action()));
        return actions;
    }

    private static String key(String userId, String targetType, String targetId) {
        return userId + "|" + targetType + "|" + targetId;
    }
}
