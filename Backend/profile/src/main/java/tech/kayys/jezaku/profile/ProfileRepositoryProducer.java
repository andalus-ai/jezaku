package tech.kayys.jezaku.profile;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/**
 * Chooses where profiles live. The store follows the datasource: with {@code quarkus.datasource.active=true}
 * (production, behind {@code JEZAKU_PROFILE_DB_ENABLED}) profiles, privacy settings and parental controls are kept
 * in PostgreSQL; otherwise they stay in process memory, as in local development and the default tests.
 */
@ApplicationScoped
class ProfileRepositoryProducer {
    @Produces
    @ApplicationScoped
    ProfileRepository profileRepository(
            InMemoryProfileRepository inMemory,
            JdbcProfileRepository jdbc,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }
}
