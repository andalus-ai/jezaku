package tech.kayys.jezaku.journeys;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Typed;

import java.time.Instant;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@ApplicationScoped
@Typed(InMemoryJourneyRepository.class)
public class InMemoryJourneyRepository implements JourneyRepository {
    private final Map<String, SessionRecord> sessions = new ConcurrentHashMap<>();
    private final Map<String, BadgeRecord> badges = new ConcurrentHashMap<>();

    @Override
    public void saveSession(SessionRecord session) {
        sessions.put(session.sessionId(), copy(session));
    }

    @Override
    public SessionRecord findSession(String sessionId) {
        return sessions.get(sessionId);
    }

    @Override
    public List<SessionRecord> findSessionsByUser(String userId) {
        return sessions.values().stream()
                .filter(session -> session.userId().equals(userId))
                .sorted(Comparator.comparing(SessionRecord::startedAt).reversed()
                        .thenComparing(SessionRecord::sessionId))
                .toList();
    }

    @Override
    public boolean saveCheckpointCompletion(String sessionId, String checkpointId, Instant completedAt) {
        boolean[] added = {false};
        sessions.computeIfPresent(sessionId, (id, session) -> {
            if (session.completedCheckpoints().containsKey(checkpointId)) {
                return session;
            }
            Map<String, Instant> completed = new LinkedHashMap<>(session.completedCheckpoints());
            completed.put(checkpointId, completedAt);
            added[0] = true;
            return new SessionRecord(session.sessionId(), session.journeyId(), session.userId(), session.status(),
                    Map.copyOf(completed), session.startedAt(), session.updatedAt(), session.completedAt());
        });
        return added[0];
    }

    @Override
    public boolean updateActiveSession(String sessionId, String status, Instant updatedAt, Instant completedAt) {
        boolean[] updated = {false};
        sessions.computeIfPresent(sessionId, (id, session) -> {
            if (!"active".equals(session.status())) {
                return session;
            }
            updated[0] = true;
            return new SessionRecord(session.sessionId(), session.journeyId(), session.userId(), status,
                    session.completedCheckpoints(), session.startedAt(), updatedAt,
                    completedAt == null ? session.completedAt() : completedAt);
        });
        return updated[0];
    }

    @Override
    public boolean saveBadgeIfAbsent(BadgeRecord badge) {
        return badges.putIfAbsent(badge.userId() + "|" + badge.badgeId(), badge) == null;
    }

    @Override
    public BadgeRecord findBadge(String userId, String badgeId) {
        return badges.get(userId + "|" + badgeId);
    }

    @Override
    public List<BadgeRecord> findBadgesByUser(String userId) {
        return badges.values().stream()
                .filter(badge -> badge.userId().equals(userId))
                .sorted(Comparator.comparing(BadgeRecord::awardedAt).reversed()
                        .thenComparing(BadgeRecord::badgeId))
                .toList();
    }

    private static SessionRecord copy(SessionRecord session) {
        return new SessionRecord(session.sessionId(), session.journeyId(), session.userId(), session.status(),
                Map.copyOf(session.completedCheckpoints()), session.startedAt(), session.updatedAt(),
                session.completedAt());
    }
}
