package tech.kayys.jezaku.discovery;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/**
 * Chooses where discovery feedback lives. The store follows the datasource: with
 * {@code quarkus.datasource.active=true} (production, behind {@code JEZAKU_DISCOVERY_DB_ENABLED}) feedback is kept in
 * PostgreSQL; otherwise it stays in process memory, as in local development and the default tests.
 */
@ApplicationScoped
class DiscoveryRepositoryProducer {
    @Produces
    @ApplicationScoped
    DiscoveryRepository discoveryRepository(
            InMemoryDiscoveryRepository inMemory,
            JdbcDiscoveryRepository jdbc,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }
}
