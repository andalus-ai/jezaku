package tech.kayys.jezaku.identity;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.identity.IdentityRepository.AccountInsert;

import java.time.Instant;
import java.util.List;

class InMemoryIdentityRepositoryTest {
    private static final Instant NOW = Instant.parse("2027-01-01T00:00:00Z");

    private static AccountRecord account(String id, String email, String username) {
        return new AccountRecord(id, email, username, "hash", "Name", "adult", "active", false, null, NOW, NOW);
    }

    @Test
    void rejectsDuplicateEmailAndUsernameAndFindsAccounts() {
        InMemoryIdentityRepository repository = new InMemoryIdentityRepository();
        AccountRecord account = account("user_1", "a@example.test", "alpha");

        assertEquals(AccountInsert.CREATED, repository.insertAccount(account));
        assertEquals(AccountInsert.EMAIL_TAKEN, repository.insertAccount(account("user_2", "a@example.test", "beta")));
        assertEquals(AccountInsert.USERNAME_TAKEN, repository.insertAccount(account("user_3", "c@example.test", "alpha")));
        assertEquals(account, repository.findAccountById("user_1"));
        assertEquals(account, repository.findAccountByEmail("a@example.test"));
        assertEquals(account, repository.findAccountByUsername("alpha"));
        assertNull(repository.findAccountById("user_2"));
    }

    @Test
    void revokesASessionOnceAndListsNewestFirst() {
        InMemoryIdentityRepository repository = new InMemoryIdentityRepository();
        SessionRecord older = new SessionRecord("s1", "user_1", "hash1", "d", NOW, NOW.plusSeconds(900),
                NOW.plusSeconds(3600), false);
        SessionRecord newer = new SessionRecord("s2", "user_1", "hash2", "d", NOW.plusSeconds(5),
                NOW.plusSeconds(905), NOW.plusSeconds(3605), false);
        repository.saveSession(older);
        repository.saveSession(newer);

        assertEquals(List.of(newer, older), repository.findSessionsByUser("user_1", 10));
        assertEquals(List.of(newer), repository.findSessionsByUser("user_1", 1));
        assertEquals(older, repository.findSessionByRefreshTokenHash("hash1"));
        assertEquals(2, repository.countActiveSessions("user_1", NOW.plusSeconds(10)));
        assertTrue(repository.revokeSessionIfActive("s1"));
        assertFalse(repository.revokeSessionIfActive("s1"));
        assertFalse(repository.revokeSessionIfActive("missing"));
        assertEquals(1, repository.countActiveSessions("user_1", NOW.plusSeconds(10)));
    }

    @Test
    void approvesAGuardianLinkOnceAndRecordsTheGuardianOnTheChild() {
        InMemoryIdentityRepository repository = new InMemoryIdentityRepository();
        repository.insertAccount(account("child", "child@example.test", "child"));
        repository.insertAccount(account("guardian", "guardian@example.test", "guardian"));
        repository.saveGuardianLink(new GuardianLinkRecord("link", "child", null, "guardian@example.test", "", "pending",
                NOW, NOW));

        GuardianLinkRecord approved = repository.approveGuardianLinkIfPending("link", "guardian", NOW.plusSeconds(1));

        assertEquals("approved", approved.status());
        assertEquals("guardian", repository.findAccountById("child").guardianUserId());
        assertNull(repository.approveGuardianLinkIfPending("link", "guardian", NOW.plusSeconds(2)));
        assertEquals(List.of(approved), repository.findGuardianLinksByUser("guardian"));
    }

    @Test
    void upsertKeepsTheDeviceCreationTimeAndUntrustingKeepsTheRow() {
        InMemoryIdentityRepository repository = new InMemoryIdentityRepository();
        repository.upsertTrustedDevice(new TrustedDeviceRecord("u", "d", "ios", "Phone", true, NOW, NOW));
        TrustedDeviceRecord renamed = repository.upsertTrustedDevice(
                new TrustedDeviceRecord("u", "d", "ios", "Renamed", true, NOW.plusSeconds(9), NOW.plusSeconds(9)));

        assertEquals(NOW, renamed.createdAt());
        assertEquals("Renamed", renamed.deviceName());
        assertEquals(1, repository.countTrustedDevices("u"));
        assertFalse(repository.untrustDevice("u", "d", NOW.plusSeconds(20)).trusted());
        assertEquals(0, repository.countTrustedDevices("u"));
        assertEquals(1, repository.findTrustedDevicesByUser("u").size());
        assertNull(repository.untrustDevice("u", "other", NOW));
    }
}
