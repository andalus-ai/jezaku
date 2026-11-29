package tech.kayys.jezaku.extensions.validation;

import java.util.Optional;

/** Resolves an active or historical publisher key record by its immutable identifiers. */
@FunctionalInterface
public interface PublisherSigningKeyResolver {
    Optional<PublisherSigningKey> find(String publisherId, String keyId);
}
