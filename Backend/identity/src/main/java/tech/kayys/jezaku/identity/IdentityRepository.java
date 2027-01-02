package tech.kayys.jezaku.identity;

import java.time.Instant;
import java.util.List;

/**
 * Storage for accounts, sessions, guardian links and trusted devices. The operations that decide who gets in are
 * atomic in the store, not check-then-act in the service: an account is created only if neither email nor username is
 * taken, and a session is revoked only once (so a refresh token can be exchanged exactly once, even by concurrent
 * requests).
 */
interface IdentityRepository {
    enum AccountInsert { CREATED, EMAIL_TAKEN, USERNAME_TAKEN }

    /** Stores a new account unless its id, email or username already exists (email and username are lower case). */
    AccountInsert insertAccount(AccountRecord account);

    AccountRecord findAccountById(String userId);

    AccountRecord findAccountByEmail(String email);

    AccountRecord findAccountByUsername(String username);

    /** Sets the status; returns the updated account or {@code null} if there is no such account. */
    AccountRecord updateAccountStatus(String userId, String status, Instant updatedAt);

    /** Replaces the stored password hash (login upgrades old hashes). */
    void updateAccountPassword(String userId, String passwordHash, Instant updatedAt);

    void saveSession(SessionRecord session);

    SessionRecord findSessionById(String sessionId);

    /** The session whose refresh token has this hash (revoked ones included), or {@code null}. */
    SessionRecord findSessionByRefreshTokenHash(String refreshTokenHash);

    /** The user's sessions, newest first, at most {@code limit}. */
    List<SessionRecord> findSessionsByUser(String userId, int limit);

    /** Revokes the session if it is not revoked yet; {@code true} for exactly one caller. */
    boolean revokeSessionIfActive(String sessionId);

    int countActiveSessions(String userId, Instant now);

    void saveGuardianLink(GuardianLinkRecord link);

    GuardianLinkRecord findGuardianLink(String linkId);

    /** Links where the user is the child or the guardian, newest first. */
    List<GuardianLinkRecord> findGuardianLinksByUser(String userId);

    /**
     * Approves a pending link and records the guardian on the child's account in one step. Returns the approved
     * link, or {@code null} if the link is no longer pending.
     */
    GuardianLinkRecord approveGuardianLinkIfPending(String linkId, String guardianUserId, Instant now);

    /** Inserts or updates the device; creation time of an existing one is kept. Returns the stored device. */
    TrustedDeviceRecord upsertTrustedDevice(TrustedDeviceRecord device);

    TrustedDeviceRecord findTrustedDevice(String userId, String deviceId);

    /** The user's devices, most recently updated first. */
    List<TrustedDeviceRecord> findTrustedDevicesByUser(String userId);

    /** Marks the device untrusted; returns it, or {@code null} if unknown. */
    TrustedDeviceRecord untrustDevice(String userId, String deviceId, Instant updatedAt);

    int countTrustedDevices(String userId);
}
