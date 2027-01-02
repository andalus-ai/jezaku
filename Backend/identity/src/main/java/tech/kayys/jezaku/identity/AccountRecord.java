package tech.kayys.jezaku.identity;

import java.time.Instant;

/** A stored account. {@code password} is the encoded hash from {@link PasswordHasher}, never the password. */
record AccountRecord(
        String userId,
        String email,
        String username,
        String password,
        String displayName,
        String ageBand,
        String status,
        boolean emailVerified,
        String guardianUserId,
        Instant createdAt,
        Instant updatedAt) {
    AccountRecord withStatus(String status, Instant updatedAt) {
        return new AccountRecord(userId, email, username, password, displayName, ageBand, status, emailVerified,
                guardianUserId, createdAt, updatedAt);
    }

    AccountRecord withPassword(String password, Instant updatedAt) {
        return new AccountRecord(userId, email, username, password, displayName, ageBand, status, emailVerified,
                guardianUserId, createdAt, updatedAt);
    }

    AccountRecord withGuardian(String guardianUserId, Instant updatedAt) {
        return new AccountRecord(userId, email, username, password, displayName, ageBand, status, emailVerified,
                guardianUserId, createdAt, updatedAt);
    }
}
