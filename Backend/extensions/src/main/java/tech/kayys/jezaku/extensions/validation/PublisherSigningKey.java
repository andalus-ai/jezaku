package tech.kayys.jezaku.extensions.validation;

import java.time.Instant;

/** Public verification key registered to one publisher. Private keys never belong in Jezaku. */
public record PublisherSigningKey(
        String publisherId,
        String keyId,
        String algorithm,
        String publicKeyX509Base64,
        Instant notBefore,
        Instant notAfter,
        Instant revokedAt) {

    public PublisherSigningKey {
        if (publisherId == null || publisherId.isBlank()) throw new IllegalArgumentException("publisherId is required");
        if (keyId == null || keyId.isBlank()) throw new IllegalArgumentException("keyId is required");
        if (!"Ed25519".equals(algorithm)) throw new IllegalArgumentException("only Ed25519 keys are supported");
        if (publicKeyX509Base64 == null || publicKeyX509Base64.isBlank()) {
            throw new IllegalArgumentException("public key is required");
        }
        if (notBefore == null || notAfter == null || !notBefore.isBefore(notAfter)) {
            throw new IllegalArgumentException("key validity interval is invalid");
        }
    }
}
