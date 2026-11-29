package tech.kayys.jezaku.extensions.validation;

import java.io.ByteArrayOutputStream;
import java.io.DataOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;

/**
 * Exact release identity covered by the publisher signature.
 * Fields are encoded with a fixed domain separator and length-prefixed UTF-8 values.
 */
public record SignedReleaseMetadata(
        String publisherId,
        String packageId,
        String version,
        String manifestSha256,
        String artifactSha256) {

    public SignedReleaseMetadata {
        requireIdentifier(publisherId, "publisherId");
        requireIdentifier(packageId, "packageId");
        if (version == null || !version.matches("^(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)(?:-[0-9A-Za-z.-]+)?(?:\\+[0-9A-Za-z.-]+)?$")) {
            throw new IllegalArgumentException("version must be semantic version");
        }
        requireDigest(manifestSha256, "manifestSha256");
        requireDigest(artifactSha256, "artifactSha256");
    }

    public byte[] canonicalBytes(String keyId) {
        if (keyId == null || !keyId.matches("^[a-zA-Z0-9._-]{3,128}$")) {
            throw new IllegalArgumentException("keyId is invalid");
        }
        try {
            ByteArrayOutputStream bytes = new ByteArrayOutputStream();
            try (DataOutputStream output = new DataOutputStream(bytes)) {
                write(output, "JEZAKU-EXTENSION-RELEASE-V1");
                write(output, "Ed25519");
                write(output, keyId);
                write(output, publisherId);
                write(output, packageId);
                write(output, version);
                write(output, manifestSha256.toLowerCase(java.util.Locale.ROOT));
                write(output, artifactSha256.toLowerCase(java.util.Locale.ROOT));
            }
            return bytes.toByteArray();
        } catch (IOException impossible) {
            throw new IllegalStateException("in-memory release encoding failed", impossible);
        }
    }

    private static void write(DataOutputStream output, String value) throws IOException {
        byte[] encoded = value.getBytes(StandardCharsets.UTF_8);
        output.writeInt(encoded.length);
        output.write(encoded);
    }

    private static void requireIdentifier(String value, String field) {
        if (value == null || !value.matches("^[a-z0-9][a-z0-9.-]{2,127}$")) {
            throw new IllegalArgumentException(field + " is invalid");
        }
    }

    private static void requireDigest(String value, String field) {
        if (value == null || !value.matches("(?i)^[a-f0-9]{64}$")) {
            throw new IllegalArgumentException(field + " must be a SHA-256 hex digest");
        }
    }
}
