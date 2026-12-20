package tech.kayys.jezaku.memory;

import jakarta.inject.Singleton;

/**
 * What the memory service resolves media ids with: the built-in seed media first (development and demos), then the
 * media service. An id neither knows is "not found".
 */
@Singleton
class ConfiguredMemoryMediaResolver implements MemoryMediaResolver {
    private final SeedMemoryMediaResolver seed;
    private final RemoteMemoryMedia remote;

    ConfiguredMemoryMediaResolver(SeedMemoryMediaResolver seed, RemoteMemoryMedia remote) {
        this.seed = seed;
        this.remote = remote;
    }

    @Override
    public MemoryMediaReference resolve(String mediaId) {
        MemoryMediaReference known = seed.resolve(mediaId);
        return known != null ? known : remote.lookup(mediaId);
    }
}
