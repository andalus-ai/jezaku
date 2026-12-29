package tech.kayys.jezaku.rewards;

import io.smallrye.mutiny.Uni;
import jakarta.annotation.PostConstruct;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.ws.rs.BadRequestException;
import org.eclipse.microprofile.config.inject.ConfigProperty;
import tech.kayys.jezaku.rewards.RewardDtos.BadgeCatalogResponse;
import tech.kayys.jezaku.rewards.RewardDtos.BadgeDefinitionResponse;
import tech.kayys.jezaku.rewards.RewardDtos.BadgeResponse;
import tech.kayys.jezaku.rewards.RewardDtos.LeaderboardEntry;
import tech.kayys.jezaku.rewards.RewardDtos.LeaderboardResponse;
import tech.kayys.jezaku.rewards.RewardDtos.RewardEventRequest;
import tech.kayys.jezaku.rewards.RewardDtos.RewardEventResponse;
import tech.kayys.jezaku.rewards.RewardDtos.RewardProfileResponse;
import tech.kayys.jezaku.rewards.RewardDtos.UserBadgesResponse;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import static tech.kayys.jezaku.taxonomy.JezakuTargetTypes.REWARD_SOURCE_TYPES;
import static tech.kayys.jezaku.validation.RequestParams.normalizeBoundedInt;
import static tech.kayys.jezaku.validation.TextParams.optionalChoice;
import static tech.kayys.jezaku.validation.TextParams.requireChoice;
import static tech.kayys.jezaku.validation.TextParams.requireText;

@ApplicationScoped
public class RewardService {
    private static final int XP_PER_LEVEL = 250;
    private static final Map<String, Integer> XP_BY_ACTION = Map.of(
            "memory_created", 40,
            "journey_completed", 120,
            "checkpoint_completed", 20,
            "event_checkin", 35,
            "helpful_comment", 15,
            "safety_report_resolved", 25,
            "daily_presence", 10);

    // The catalog is code, filled once at start and only read afterwards.
    private final Map<String, BadgeDefinition> badgeCatalog = new LinkedHashMap<>();

    @Inject
    RewardRepository repository;

    /**
     * Demo XP events are loaded unless {@code jezaku.rewards.seed-demo-data} says otherwise. When it is not set they
     * go only into the in-memory store: a real database must not receive demo users on every start.
     */
    @ConfigProperty(name = "jezaku.rewards.seed-demo-data")
    Optional<Boolean> seedDemoData;

    @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false")
    boolean databaseActive;

    @PostConstruct
    void initialize() {
        seedCatalog();
        if (seedDemoData.orElse(!databaseActive)) {
            seedEvents();
        }
    }

    public Uni<RewardEventResponse> recordEvent(RewardEventRequest request) {
        return Uni.createFrom().item(() -> {
            validateEvent(request);
            String userId = requireText(request.userId(), "userId");
            String action = normalizeAction(request.action());
            String sourceType = normalizeSourceType(request.sourceType());
            String sourceId = requireText(request.sourceId(), "sourceId");
            Instant occurredAt = request.occurredAt() == null
                    ? now()
                    : request.occurredAt().truncatedTo(ChronoUnit.MICROS);
            RewardEventRecord record = new RewardEventRecord(
                    "reward_event_" + UUID.randomUUID(),
                    userId,
                    action,
                    sourceType,
                    sourceId,
                    XP_BY_ACTION.get(action),
                    occurredAt,
                    now());
            if (!repository.saveEventIfAbsent(record)) {
                // The same source event was reported before (possibly a moment ago by a concurrent request).
                RewardEventRecord existing = repository.findEvent(userId, action, sourceType, sourceId);
                return toEventResponse(existing.withXpAwarded(0), List.of(), true);
            }
            List<BadgeRecord> newlyAwarded = evaluateBadges(userId, record.createdAt());
            return toEventResponse(record, newlyAwarded, false);
        });
    }

    public Uni<RewardProfileResponse> profile(String userId) {
        return Uni.createFrom().item(() -> profileResponse(requireText(userId, "userId")));
    }

    public Uni<UserBadgesResponse> userBadges(String userId) {
        return Uni.createFrom().item(() -> {
            String normalizedUserId = requireText(userId, "userId");
            List<BadgeResponse> result = repository.findBadgesByUser(normalizedUserId).stream()
                    .map(this::toBadgeResponse)
                    .toList();
            return new UserBadgesResponse(normalizedUserId, result.size(), result);
        });
    }

    public Uni<LeaderboardResponse> leaderboard(String scope, Integer limit) {
        return Uni.createFrom().item(() -> {
            String normalizedScope = normalizeScope(scope);
            int normalizedLimit = normalizeLimit(limit);
            Instant since = "weekly".equals(normalizedScope) ? Instant.now().minus(7, ChronoUnit.DAYS) : null;
            // Only the users on the board are loaded in full, for their level, badges and streak.
            List<RewardUserXp> top = repository.topUsersByXp(since, normalizedLimit);
            List<LeaderboardEntry> ranked = new ArrayList<>();
            for (int i = 0; i < top.size(); i++) {
                ranked.add(leaderboardEntry(i + 1, top.get(i)));
            }
            return new LeaderboardResponse(normalizedScope, ranked.size(), ranked);
        });
    }

    public Uni<BadgeCatalogResponse> badges() {
        return Uni.createFrom().item(() -> {
            List<BadgeDefinitionResponse> result = badgeCatalog.values().stream()
                    .sorted(Comparator.comparingInt(BadgeDefinition::priority))
                    .map(definition -> new BadgeDefinitionResponse(
                            definition.badgeId(),
                            definition.title(),
                            definition.description(),
                            definition.category(),
                            definition.priority()))
                    .toList();
            return new BadgeCatalogResponse(result.size(), result);
        });
    }

    private void seedCatalog() {
        addBadge("badge_first_memory", "First Memory", "Created a first public memory capture.", "memory", 10);
        addBadge("badge_anchor_loop", "Anchor Loop Finisher", "Completed the campus anchor loop journey.", "journey", 20);
        addBadge("badge_event_regular", "Event Regular", "Checked in to three spatial events.", "event", 30);
        addBadge("badge_week_streak", "Seven Day Signal", "Kept activity alive for seven consecutive days.", "streak", 40);
        addBadge("badge_helpful_neighbor", "Helpful Neighbor", "Left three helpful comments.", "social", 50);
        addBadge("badge_safety_helper", "Safety Helper", "Resolved a safety report.", "safety", 60);
    }

    private void seedEvents() {
        Instant now = now();
        seedEvent("user_current", "memory_created", "memory", "memory_seed_courtyard", now.minusSeconds(3_600));
        seedEvent("user_current", "event_checkin", "event", "event_seed_campus_walk", now.minusSeconds(2_800));
        seedEvent("user_current", "helpful_comment", "comment", "comment_seed_courtyard", now.minusSeconds(1_900));
        seedEvent("user_rooftop", "memory_created", "memory", "memory_seed_rooftop", now.minusSeconds(3_400));
        seedEvent("user_rooftop", "journey_completed", "journey", "journey_seed_anchor_loop", now.minusSeconds(1_500));
    }

    private void addBadge(String badgeId, String title, String description, String category, int priority) {
        badgeCatalog.put(badgeId, new BadgeDefinition(badgeId, title, description, category, priority));
    }

    private void seedEvent(String userId, String action, String sourceType, String sourceId, Instant occurredAt) {
        RewardEventRecord record = new RewardEventRecord(
                "reward_event_seed_" + sourceId,
                userId,
                action,
                sourceType,
                sourceId,
                XP_BY_ACTION.get(action),
                occurredAt,
                occurredAt);
        repository.saveEventIfAbsent(record);
        evaluateBadges(userId, occurredAt);
    }

    private void validateEvent(RewardEventRequest request) {
        if (request == null) {
            throw new BadRequestException("Request body is required");
        }
        requireText(request.userId(), "userId");
        normalizeAction(request.action());
        normalizeSourceType(request.sourceType());
        requireText(request.sourceId(), "sourceId");
    }

    private RewardProfileResponse profileResponse(String userId) {
        List<RewardEventRecord> history = repository.findEventsByUser(userId);
        int totalXp = totalXp(history);
        List<BadgeResponse> badgeResponses = repository.findBadgesByUser(userId).stream()
                .map(this::toBadgeResponse)
                .toList();
        List<RewardEventResponse> recentEvents = history.stream()
                .sorted(Comparator.comparing(RewardEventRecord::occurredAt).reversed())
                .limit(10)
                .map(event -> toEventResponse(event, totalXp, List.of(), false))
                .toList();
        return new RewardProfileResponse(
                userId,
                totalXp,
                level(totalXp),
                totalXp % XP_PER_LEVEL,
                XP_PER_LEVEL,
                streakDays(history),
                lastActivityDate(history),
                badgeResponses.size(),
                badgeResponses,
                recentEvents);
    }

    private LeaderboardEntry leaderboardEntry(int rank, RewardUserXp scored) {
        List<RewardEventRecord> history = repository.findEventsByUser(scored.userId());
        return new LeaderboardEntry(rank, scored.userId(), scored.xp(), level(totalXp(history)),
                repository.findBadgesByUser(scored.userId()).size(), streakDays(history));
    }

    private List<BadgeRecord> evaluateBadges(String userId, Instant earnedAt) {
        List<RewardEventRecord> history = repository.findEventsByUser(userId);
        List<BadgeRecord> awarded = new ArrayList<>();
        if (actionCount(history, "memory_created") >= 1) {
            awardIfAbsent(userId, "badge_first_memory", earnedAt, awarded);
        }
        if (hasEvent(history, "journey_completed", "journey_seed_anchor_loop")) {
            awardIfAbsent(userId, "badge_anchor_loop", earnedAt, awarded);
        }
        if (actionCount(history, "event_checkin") >= 3) {
            awardIfAbsent(userId, "badge_event_regular", earnedAt, awarded);
        }
        if (streakDays(history) >= 7) {
            awardIfAbsent(userId, "badge_week_streak", earnedAt, awarded);
        }
        if (actionCount(history, "helpful_comment") >= 3) {
            awardIfAbsent(userId, "badge_helpful_neighbor", earnedAt, awarded);
        }
        if (actionCount(history, "safety_report_resolved") >= 1) {
            awardIfAbsent(userId, "badge_safety_helper", earnedAt, awarded);
        }
        return awarded;
    }

    /** Awards the badge and adds it to {@code awarded} only when the user did not have it yet. */
    private void awardIfAbsent(String userId, String badgeId, Instant earnedAt, List<BadgeRecord> awarded) {
        BadgeDefinition definition = badgeCatalog.get(badgeId);
        BadgeRecord record = new BadgeRecord(
                userId,
                definition.badgeId(),
                definition.title(),
                definition.description(),
                definition.category(),
                earnedAt);
        if (repository.saveBadgeIfAbsent(record)) {
            awarded.add(record);
        }
    }

    private RewardEventResponse toEventResponse(RewardEventRecord event, List<BadgeRecord> badgesAwarded, boolean duplicate) {
        return toEventResponse(event, totalXp(repository.findEventsByUser(event.userId())), badgesAwarded, duplicate);
    }

    private RewardEventResponse toEventResponse(RewardEventRecord event, int totalXp, List<BadgeRecord> badgesAwarded,
            boolean duplicate) {
        return new RewardEventResponse(
                event.eventId(),
                event.userId(),
                event.action(),
                event.sourceType(),
                event.sourceId(),
                event.xpAwarded(),
                totalXp,
                level(totalXp),
                badgesAwarded.stream().map(this::toBadgeResponse).toList(),
                duplicate,
                event.occurredAt(),
                event.createdAt());
    }

    private BadgeResponse toBadgeResponse(BadgeRecord badge) {
        return new BadgeResponse(
                badge.userId(),
                badge.badgeId(),
                badge.title(),
                badge.description(),
                badge.category(),
                badge.earnedAt());
    }

    private static Instant now() {
        // The database keeps microseconds; keeping them here makes what we answer equal to what is stored.
        return Instant.now().truncatedTo(ChronoUnit.MICROS);
    }

    private int totalXp(List<RewardEventRecord> history) {
        return history.stream().mapToInt(RewardEventRecord::xpAwarded).sum();
    }

    private int level(int totalXp) {
        return (totalXp / XP_PER_LEVEL) + 1;
    }

    private int actionCount(List<RewardEventRecord> history, String action) {
        return (int) history.stream().filter(event -> event.action().equals(action)).count();
    }

    private boolean hasEvent(List<RewardEventRecord> history, String action, String sourceId) {
        return history.stream()
                .anyMatch(event -> event.action().equals(action) && event.sourceId().equals(sourceId));
    }

    private int streakDays(List<RewardEventRecord> history) {
        List<LocalDate> dates = history.stream()
                .map(event -> event.occurredAt().atZone(ZoneOffset.UTC).toLocalDate())
                .distinct()
                .sorted(Comparator.reverseOrder())
                .toList();
        if (dates.isEmpty()) {
            return 0;
        }
        int streak = 1;
        LocalDate expected = dates.get(0).minusDays(1);
        for (int i = 1; i < dates.size(); i++) {
            LocalDate date = dates.get(i);
            if (date.equals(expected)) {
                streak++;
                expected = expected.minusDays(1);
            } else if (date.isBefore(expected)) {
                break;
            }
        }
        return streak;
    }

    private LocalDate lastActivityDate(List<RewardEventRecord> history) {
        return history.stream()
                .map(RewardEventRecord::occurredAt)
                .max(Instant::compareTo)
                .map(instant -> instant.atZone(ZoneOffset.UTC).toLocalDate())
                .orElse(null);
    }

    private String normalizeAction(String value) {
        return requireChoice(value, XP_BY_ACTION.keySet(), "action");
    }

    private String normalizeSourceType(String value) {
        return requireChoice(value, REWARD_SOURCE_TYPES, "sourceType");
    }

    private String normalizeScope(String value) {
        return optionalChoice(value, "global", Set.of("global", "weekly"), "scope", "scope must be global or weekly");
    }

    private int normalizeLimit(Integer limit) {
        return normalizeBoundedInt(limit, 20, 1, 100, "limit");
    }

    private record BadgeDefinition(
            String badgeId,
            String title,
            String description,
            String category,
            int priority) {
    }
}
