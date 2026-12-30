package tech.kayys.jezaku.engagement;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/**
 * Chooses where reactions, comments and bookmarks live. The store follows the datasource: with
 * {@code quarkus.datasource.active=true} (production, behind {@code JEZAKU_ENGAGEMENT_DB_ENABLED}) they are kept in
 * PostgreSQL; otherwise they stay in process memory, as in local development and the default tests.
 */
@ApplicationScoped
class EngagementRepositoryProducer {
    @Produces
    @ApplicationScoped
    EngagementRepository engagementRepository(
            InMemoryEngagementRepository inMemory,
            JdbcEngagementRepository jdbc,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }
}
