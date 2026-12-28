package tech.kayys.jezaku.profile;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.test.common.QuarkusTestResource;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.profile.ProfileDtos.ParentalControls;
import tech.kayys.jezaku.profile.ProfileDtos.PrivacySettings;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

/**
 * Exercises the PostgreSQL profile store, its Flyway migration and the store selection against a real database.
 * Records written through the repository must read back unchanged.
 */
@QuarkusTest
// Without restrictToAnnotatedClass the container's datasource settings would reach every @QuarkusTest in this
// module and defeat the datasource-free tests.
@QuarkusTestResource(value = PostgresProfileTestResource.class, restrictToAnnotatedClass = true)
class JdbcProfileRepositoryPostgresTest {
    private static final Instant NOW = Instant.now().truncatedTo(ChronoUnit.MILLIS);
    private static final PrivacySettings OPEN = new PrivacySettings("approximate", true, 50.0, true, true);
    private static final PrivacySettings HIDDEN = new PrivacySettings("off", false, 1_000.0, false, false);
    private static final ParentalControls NO_CONTROLS =
            new ParentalControls(false, null, 120, false, false, List.of(), "22:00", "06:00");

    @Inject
    ProfileRepository repository;

    @Inject
    JdbcProfileRepository jdbcRepository;

    private static String id(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    private static ProfileRecord profile(String userId, String displayName, String handle, List<String> interests,
            PrivacySettings privacy) {
        return new ProfileRecord(
                userId, displayName, handle, "Bio of " + displayName, "https://cdn.jezaku.local/" + userId + ".jpg",
                "adult", interests, privacy, NO_CONTROLS, NOW.minusSeconds(60), NOW);
    }

    @Test
    void storeIsTheDatabaseStoreAndDemoProfilesAreNotWrittenToIt() {
        // The injected store is a client proxy, so only behaviour tells the stores apart: a row written through
        // it must be visible to the JDBC store, which an in-memory store would not satisfy.
        String userId = id("user_probe");
        repository.save(profile(userId, "Probe", id("probe"), List.of(), OPEN));

        assertEquals(userId, jdbcRepository.findById(userId).userId());
        assertNull(jdbcRepository.findById("user_current"));
        assertNull(jdbcRepository.findById("user_rooftop"));
        assertNull(jdbcRepository.findById("teen_explorer"));
    }

    @Test
    void profileRoundTripsWithParentalControls() {
        ProfileRecord teen = new ProfileRecord(
                id("teen"), "Nara", id("nara"), "", "", "teen", List.of("events", "friends"),
                new PrivacySettings("approximate", false, 100.0, false, false),
                new ParentalControls(true, "guardian_1", 90, true, true, List.of("public_wall", "chat"), "21:00", "06:00"),
                NOW.minusSeconds(120), NOW);
        ProfileRecord sparse = profile(id("user"), "Sparse", id("sparse"), List.of(), HIDDEN);

        repository.save(teen);
        repository.save(sparse);

        assertEquals(teen, repository.findById(teen.userId()));
        assertEquals(sparse, repository.findById(sparse.userId()));
        assertNull(repository.findById("user_missing"));
    }

    @Test
    void savingAgainUpdatesTheSameRow() {
        ProfileRecord original = profile(id("user"), "Before", id("before"), List.of("a"), OPEN);
        repository.save(original);
        ProfileRecord changed = original.withPrivacy(HIDDEN, NOW.plusSeconds(10))
                .withParentalControls(new ParentalControls(true, "guardian_2", 60, true, false, List.of("x"), null, null),
                        NOW.plusSeconds(11));
        repository.save(changed);

        assertEquals(changed, repository.findById(original.userId()));
    }

    @Test
    void searchMatchesNameHandleAndInterestsCaseInsensitively() {
        String tag = "zq" + UUID.randomUUID().toString().substring(0, 6);
        ProfileRecord byName = profile(id("user"), "Alya " + tag.toUpperCase(), id("h"), List.of(), OPEN);
        ProfileRecord byHandle = profile(id("user"), "Bima", "bima." + tag, List.of(), OPEN);
        ProfileRecord byInterest = profile(id("user"), "Citra", id("c"), List.of("Photo-" + tag), OPEN);
        ProfileRecord unrelated = profile(id("user"), "Dewa", id("d"), List.of("trails"), OPEN);
        ProfileRecord hidden = profile(id("user"), "Eka " + tag, id("e"), List.of(), HIDDEN);
        List.of(byName, byHandle, byInterest, unrelated, hidden).forEach(repository::save);

        List<String> found = repository.searchDiscoverable(tag).stream().map(ProfileRecord::userId).toList();

        // Ordered by display name: Alya..., Bima, Citra. The profile that is not discoverable is left out.
        assertEquals(List.of(byName.userId(), byHandle.userId(), byInterest.userId()), found);
        assertFalse(found.contains(hidden.userId()));
    }

    @Test
    void searchTreatsLikeWildcardsInTheQueryAsPlainText() {
        String tag = UUID.randomUUID().toString().substring(0, 6);
        ProfileRecord literal = profile(id("user"), "Fifty%" + tag, id("f"), List.of(), OPEN);
        ProfileRecord other = profile(id("user"), "Fiftyx" + tag, id("g"), List.of(), OPEN);
        repository.save(literal);
        repository.save(other);

        assertEquals(List.of(literal.userId()),
                repository.searchDiscoverable("fifty%" + tag).stream().map(ProfileRecord::userId).toList());
        assertEquals(List.of(),
                repository.searchDiscoverable("_" + tag).stream().map(ProfileRecord::userId).toList());
        assertTrue(repository.searchDiscoverable("no-such-profile-" + tag).isEmpty());
    }
}
