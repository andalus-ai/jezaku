package tech.kayys.jezaku.spatial;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/**
 * Chooses where anchors and trails live. The store follows the datasource: with {@code quarkus.datasource.active=true}
 * (production, behind {@code JEZAKU_SPATIAL_DB_ENABLED}) they are kept in PostgreSQL; otherwise in process memory, as in
 * local development and the default tests.
 */
@ApplicationScoped
class SpatialRepositoryProducer {
    @Produces
    @ApplicationScoped
    SpatialRepository spatialRepository(
            InMemorySpatialRepository inMemory,
            JdbcSpatialRepository jdbc,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }
}
