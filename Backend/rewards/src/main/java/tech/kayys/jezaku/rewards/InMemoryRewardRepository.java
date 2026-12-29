package tech.kayys.jezaku.rewards;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Typed;

import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.stream.Collectors;

@ApplicationScoped
@Typed(InMemoryRewardRepository.class)
public class InMemoryRewardRepository implements RewardRepository {
    private final Map<String, RewardEventRecord> events = new ConcurrentHashMap<>();
    private final Map<String, BadgeRecord> badges = new ConcurrentHashMap<>();

    @Override
    public boolean saveEventIfAbsent(RewardEventRecord event) {
        return events.putIfAbsent(eventKey(event.userId(), event.action(), event.sourceType(), event.sourceId()),
                event) == null;
    }

    @Override
    public RewardEventRecord findEvent(String userId, String action, String sourceType, String sourceId) {
        return events.get(eventKey(userId, action, sourceType, sourceId));
    }

    @Override
    public List<RewardEventRecord> findEventsByUser(String userId) {
        return events.values().stream().filter(event -> event.userId().equals(userId)).toList();
    }

    @Override
    public boolean saveBadgeIfAbsent(BadgeRecord badge) {
        return badges.putIfAbsent(badge.userId() + "|" + badge.badgeId(), badge) == null;
    }

    @Override
    public List<BadgeRecord> findBadgesByUser(String userId) {
        return badges.values().stream()
                .filter(badge -> badge.userId().equals(userId))
                .sorted(Comparator.comparing(BadgeRecord::earnedAt).reversed()
                        .thenComparing(BadgeRecord::badgeId))
                .toList();
    }

    @Override
    public List<RewardUserXp> topUsersByXp(Instant since, int limit) {
        Map<String, Integer> xpByUser = events.values().stream()
                .filter(event -> since == null || !event.occurredAt().isBefore(since))
                .collect(Collectors.groupingBy(RewardEventRecord::userId,
                        Collectors.summingInt(RewardEventRecord::xpAwarded)));
        return xpByUser.entrySet().stream()
                .filter(entry -> entry.getValue() > 0)
                .map(entry -> new RewardUserXp(entry.getKey(), entry.getValue()))
                .sorted(Comparator.comparingInt(RewardUserXp::xp).reversed().thenComparing(RewardUserXp::userId))
                .limit(limit)
                .toList();
    }

    private static String eventKey(String userId, String action, String sourceType, String sourceId) {
        return userId + "|" + action + "|" + sourceType + "|" + sourceId;
    }
}
