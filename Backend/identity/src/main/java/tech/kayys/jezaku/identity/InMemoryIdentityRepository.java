package tech.kayys.jezaku.identity;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Typed;

import java.time.Instant;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * In-process store for local development and the default tests. All operations are synchronized so the atomic
 * guarantees of {@link IdentityRepository} hold here too.
 */
@ApplicationScoped
@Typed(InMemoryIdentityRepository.class)
public class InMemoryIdentityRepository implements IdentityRepository {
    private final Map<String, AccountRecord> accounts = new HashMap<>();
    private final Map<String, String> accountIdByEmail = new HashMap<>();
    private final Map<String, String> accountIdByUsername = new HashMap<>();
    private final Map<String, SessionRecord> sessions = new HashMap<>();
    private final Map<String, String> sessionIdByRefreshTokenHash = new HashMap<>();
    private final Map<String, GuardianLinkRecord> guardianLinks = new HashMap<>();
    private final Map<String, TrustedDeviceRecord> trustedDevices = new HashMap<>();

    @Override
    public synchronized AccountInsert insertAccount(AccountRecord account) {
        if (accountIdByEmail.containsKey(account.email())) {
            return AccountInsert.EMAIL_TAKEN;
        }
        if (accountIdByUsername.containsKey(account.username()) || accounts.containsKey(account.userId())) {
            return AccountInsert.USERNAME_TAKEN;
        }
        accounts.put(account.userId(), account);
        accountIdByEmail.put(account.email(), account.userId());
        accountIdByUsername.put(account.username(), account.userId());
        return AccountInsert.CREATED;
    }

    @Override
    public synchronized AccountRecord findAccountById(String userId) {
        return accounts.get(userId);
    }

    @Override
    public synchronized AccountRecord findAccountByEmail(String email) {
        String userId = accountIdByEmail.get(email);
        return userId == null ? null : accounts.get(userId);
    }

    @Override
    public synchronized AccountRecord findAccountByUsername(String username) {
        String userId = accountIdByUsername.get(username);
        return userId == null ? null : accounts.get(userId);
    }

    @Override
    public synchronized AccountRecord updateAccountStatus(String userId, String status, Instant updatedAt) {
        AccountRecord account = accounts.get(userId);
        if (account == null) {
            return null;
        }
        AccountRecord updated = account.withStatus(status, updatedAt);
        accounts.put(userId, updated);
        return updated;
    }

    @Override
    public synchronized void updateAccountPassword(String userId, String passwordHash, Instant updatedAt) {
        AccountRecord account = accounts.get(userId);
        if (account != null) {
            accounts.put(userId, account.withPassword(passwordHash, updatedAt));
        }
    }

    @Override
    public synchronized void saveSession(SessionRecord session) {
        sessions.put(session.sessionId(), session);
        sessionIdByRefreshTokenHash.put(session.refreshTokenHash(), session.sessionId());
    }

    @Override
    public synchronized SessionRecord findSessionById(String sessionId) {
        return sessions.get(sessionId);
    }

    @Override
    public synchronized SessionRecord findSessionByRefreshTokenHash(String refreshTokenHash) {
        String sessionId = sessionIdByRefreshTokenHash.get(refreshTokenHash);
        return sessionId == null ? null : sessions.get(sessionId);
    }

    @Override
    public synchronized List<SessionRecord> findSessionsByUser(String userId, int limit) {
        return sessions.values().stream()
                .filter(session -> session.userId().equals(userId))
                .sorted(Comparator.comparing(SessionRecord::issuedAt).reversed()
                        .thenComparing(SessionRecord::sessionId))
                .limit(Math.max(limit, 0))
                .toList();
    }

    @Override
    public synchronized boolean revokeSessionIfActive(String sessionId) {
        SessionRecord session = sessions.get(sessionId);
        if (session == null || session.revoked()) {
            return false;
        }
        sessions.put(sessionId, session.revoke());
        return true;
    }

    @Override
    public synchronized int countActiveSessions(String userId, Instant now) {
        return (int) sessions.values().stream()
                .filter(session -> session.userId().equals(userId))
                .filter(session -> !session.revoked())
                .filter(session -> session.expiresAt().isAfter(now))
                .count();
    }

    @Override
    public synchronized void saveGuardianLink(GuardianLinkRecord link) {
        guardianLinks.put(link.id(), link);
    }

    @Override
    public synchronized GuardianLinkRecord findGuardianLink(String linkId) {
        return guardianLinks.get(linkId);
    }

    @Override
    public synchronized List<GuardianLinkRecord> findGuardianLinksByUser(String userId) {
        return guardianLinks.values().stream()
                .filter(link -> link.childUserId().equals(userId) || userId.equals(link.guardianUserId()))
                .sorted(Comparator.comparing(GuardianLinkRecord::createdAt).reversed()
                        .thenComparing(GuardianLinkRecord::id))
                .toList();
    }

    @Override
    public synchronized GuardianLinkRecord approveGuardianLinkIfPending(
            String linkId,
            String guardianUserId,
            Instant now) {
        GuardianLinkRecord link = guardianLinks.get(linkId);
        if (link == null || !"pending".equals(link.status())) {
            return null;
        }
        GuardianLinkRecord approved = link.approve(guardianUserId, now);
        guardianLinks.put(linkId, approved);
        AccountRecord child = accounts.get(link.childUserId());
        if (child != null) {
            accounts.put(child.userId(), child.withGuardian(guardianUserId, now));
        }
        return approved;
    }

    @Override
    public synchronized TrustedDeviceRecord upsertTrustedDevice(TrustedDeviceRecord device) {
        String key = key(device.userId(), device.deviceId());
        TrustedDeviceRecord existing = trustedDevices.get(key);
        TrustedDeviceRecord stored = existing == null ? device : new TrustedDeviceRecord(
                device.userId(), device.deviceId(), device.platform(), device.deviceName(), device.trusted(),
                existing.createdAt(), device.updatedAt());
        trustedDevices.put(key, stored);
        return stored;
    }

    @Override
    public synchronized TrustedDeviceRecord findTrustedDevice(String userId, String deviceId) {
        return trustedDevices.get(key(userId, deviceId));
    }

    @Override
    public synchronized List<TrustedDeviceRecord> findTrustedDevicesByUser(String userId) {
        return trustedDevices.values().stream()
                .filter(device -> device.userId().equals(userId))
                .sorted(Comparator.comparing(TrustedDeviceRecord::updatedAt).reversed()
                        .thenComparing(TrustedDeviceRecord::deviceId))
                .toList();
    }

    @Override
    public synchronized TrustedDeviceRecord untrustDevice(String userId, String deviceId, Instant updatedAt) {
        String key = key(userId, deviceId);
        TrustedDeviceRecord device = trustedDevices.get(key);
        if (device == null) {
            return null;
        }
        TrustedDeviceRecord updated = device.withTrusted(false, updatedAt);
        trustedDevices.put(key, updated);
        return updated;
    }

    @Override
    public synchronized int countTrustedDevices(String userId) {
        return (int) trustedDevices.values().stream()
                .filter(device -> device.userId().equals(userId))
                .filter(TrustedDeviceRecord::trusted)
                .count();
    }

    private static String key(String userId, String deviceId) {
        return userId + "->" + deviceId;
    }
}
