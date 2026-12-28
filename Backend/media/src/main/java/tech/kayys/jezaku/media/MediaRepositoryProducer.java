package tech.kayys.jezaku.media;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/**
 * Chooses where media lives. The store follows the datasource: with {@code quarkus.datasource.active=true}
 * (production, behind {@code JEZAKU_MEDIA_DB_ENABLED}) uploads, media, moderation history, the lifecycle event
 * feed and the memory sync state are kept in PostgreSQL; otherwise they stay in process memory, as in local
 * development and the default tests. One switch, so the event feed and the media it describes cannot end up in
 * different stores.
 */
@ApplicationScoped
class MediaRepositoryProducer {
    @Produces
    @ApplicationScoped
    MediaRepository mediaRepository(
            InMemoryMediaRepository inMemory,
            JdbcMediaRepository jdbc,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }

    @Produces
    @ApplicationScoped
    MediaMemorySnapshotSyncOpsStore mediaMemorySnapshotSyncOpsStore(
            InMemoryMediaRepository inMemory,
            JdbcMediaRepository jdbc,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }
}
