package tech.kayys.jezaku.identity;

import java.time.Instant;

/**
 * A stored session. Neither token is kept: the access token is a signed JWT that is verified and then matched to this
 * row by session id, and the refresh token is kept only as {@code refreshTokenHash} (SHA-256 of the random token), so a
 * leaked store cannot be used to refresh a session.
 */
record SessionRecord(
        String sessionId,
        String userId,
        String refreshTokenHash,
        String deviceId,
        Instant issuedAt,
        Instant expiresAt,
        Instant refreshExpiresAt,
        boolean revoked) {
    SessionRecord revoke() {
        return new SessionRecord(sessionId, userId, refreshTokenHash, deviceId, issuedAt, expiresAt,
                refreshExpiresAt, true);
    }
}
