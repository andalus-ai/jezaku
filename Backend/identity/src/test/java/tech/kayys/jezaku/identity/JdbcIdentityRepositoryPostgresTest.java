package tech.kayys.jezaku.identity;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.test.common.QuarkusTestResource;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import jakarta.ws.rs.ForbiddenException;
import jakarta.ws.rs.WebApplicationException;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.identity.IdentityDtos.AccountCreateRequest;
import tech.kayys.jezaku.identity.IdentityDtos.GuardianLinkApprovalRequest;
import tech.kayys.jezaku.identity.IdentityDtos.GuardianLinkCreateRequest;
import tech.kayys.jezaku.identity.IdentityDtos.LoginRequest;
import tech.kayys.jezaku.identity.IdentityDtos.RefreshSessionRequest;
import tech.kayys.jezaku.identity.IdentityDtos.SessionResponse;
import tech.kayys.jezaku.identity.IdentityRepository.AccountInsert;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Exercises the PostgreSQL identity store, its Flyway migrations and the store selection against a real database,
 * including the guarantees login security depends on: unique registration and single-use refresh tokens under
 * concurrent requests, and no plaintext refresh tokens at rest.
 */
@QuarkusTest
// Without restrictToAnnotatedClass the container's datasource settings would reach every @QuarkusTest in this
// module and defeat the datasource-free tests.
@QuarkusTestResource(value = PostgresIdentityTestResource.class, restrictToAnnotatedClass = true)
class JdbcIdentityRepositoryPostgresTest {
    // Postgres stores microseconds; whole seconds keep equality exact.
    private static final Instant NOW = Instant.now().truncatedTo(ChronoUnit.SECONDS);

    @Inject
    IdentityRepository repository;

    @Inject
    JdbcIdentityRepository jdbcRepository;

    @Inject
    IdentityService service;

    private static String id(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    private static AccountRecord account(String userId, String email, String username) {
        return new AccountRecord(userId, email, username, "pbkdf2$hash", "Display " + username, "adult", "active",
                false, null, NOW, NOW);
    }

    private AccountRecord newAccount() {
        String suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        AccountRecord account = account(id("user"), suffix + "@example.test", "user" + suffix);
        assertEquals(AccountInsert.CREATED, repository.insertAccount(account));
        return account;
    }

    private static SessionRecord session(String userId, String refreshTokenHash, Instant issuedAt) {
        return new SessionRecord(id("session"), userId, refreshTokenHash, "pixel-1", issuedAt,
                issuedAt.plusSeconds(900), issuedAt.plusSeconds(86_400), false);
    }

    @Test
    void storeIsTheDatabaseStore() {
        // The injected store is a client proxy, so only behaviour tells the stores apart: a row written through it
        // must be visible to the JDBC store, which an in-memory store would not satisfy.
        AccountRecord account = newAccount();
        assertEquals(account, jdbcRepository.findAccountById(account.userId()));
    }

    @Test
    void accountsRoundTripAndAreFoundByIdEmailAndUsername() {
        AccountRecord account = newAccount();

        assertEquals(account, repository.findAccountById(account.userId()));
        assertEquals(account, repository.findAccountByEmail(account.email()));
        assertEquals(account, repository.findAccountByUsername(account.username()));
        assertNull(repository.findAccountById(id("user_missing")));
        assertNull(repository.findAccountByEmail("nobody@example.test"));
        assertNull(repository.findAccountByUsername("nobody_here"));
    }

    @Test
    void duplicateEmailOrUsernameIsRejectedAndNothingIsStored() {
        AccountRecord account = newAccount();

        assertEquals(AccountInsert.EMAIL_TAKEN,
                repository.insertAccount(account(id("user"), account.email(), "other" + UUID.randomUUID().toString().substring(0, 8))));
        assertEquals(AccountInsert.USERNAME_TAKEN,
                repository.insertAccount(account(id("user"), "other" + UUID.randomUUID() + "@example.test", account.username())));
        // Email is checked first when both clash.
        assertEquals(AccountInsert.EMAIL_TAKEN,
                repository.insertAccount(account(id("user"), account.email(), account.username())));
        assertEquals(account, repository.findAccountById(account.userId()));
    }

    @Test
    void statusAndPasswordUpdatesKeepTheRestOfTheAccount() {
        AccountRecord account = newAccount();

        AccountRecord suspended = repository.updateAccountStatus(account.userId(), "suspended", NOW.plusSeconds(5));
        assertEquals(account.withStatus("suspended", NOW.plusSeconds(5)), suspended);
        repository.updateAccountPassword(account.userId(), "pbkdf2$new", NOW.plusSeconds(9));

        AccountRecord stored = repository.findAccountById(account.userId());
        assertEquals("suspended", stored.status());
        assertEquals("pbkdf2$new", stored.password());
        assertEquals(NOW.plusSeconds(9), stored.updatedAt());
        assertEquals(NOW, stored.createdAt());
        assertNull(repository.updateAccountStatus(id("user_missing"), "active", NOW));
    }

    @Test
    void sessionsAreFoundByIdAndRefreshHashAndRevokedExactlyOnce() {
        AccountRecord account = newAccount();
        String hash = "h".repeat(63) + "1";
        SessionRecord session = session(account.userId(), hash, NOW);
        repository.saveSession(session);

        assertEquals(session, repository.findSessionById(session.sessionId()));
        assertEquals(session, repository.findSessionByRefreshTokenHash(hash));
        assertNull(repository.findSessionByRefreshTokenHash("x".repeat(64)));
        assertEquals(1, repository.countActiveSessions(account.userId(), NOW.plusSeconds(60)));
        assertEquals(0, repository.countActiveSessions(account.userId(), NOW.plusSeconds(901)));

        assertTrue(repository.revokeSessionIfActive(session.sessionId()));
        assertFalse(repository.revokeSessionIfActive(session.sessionId()));
        assertFalse(repository.revokeSessionIfActive(id("session_missing")));
        assertTrue(repository.findSessionByRefreshTokenHash(hash).revoked());
        assertEquals(0, repository.countActiveSessions(account.userId(), NOW.plusSeconds(60)));
    }

    @Test
    void sessionsAreListedNewestFirstAndLimited() {
        AccountRecord account = newAccount();
        SessionRecord oldest = session(account.userId(), "a".repeat(63) + "1", NOW);
        SessionRecord middle = session(account.userId(), "a".repeat(63) + "2", NOW.plusSeconds(10));
        SessionRecord newest = session(account.userId(), "a".repeat(63) + "3", NOW.plusSeconds(20));
        for (SessionRecord session : List.of(oldest, newest, middle)) {
            repository.saveSession(session);
        }

        assertEquals(List.of(newest, middle, oldest), repository.findSessionsByUser(account.userId(), 10));
        assertEquals(List.of(newest, middle), repository.findSessionsByUser(account.userId(), 2));
        assertTrue(repository.findSessionsByUser(account.userId(), 0).isEmpty());
        assertTrue(repository.findSessionsByUser(id("user_none"), 10).isEmpty());
    }

    @Test
    void concurrentRevokesOfOneSessionSucceedForExactlyOneCaller() throws Exception {
        AccountRecord account = newAccount();
        SessionRecord session = session(account.userId(), "b".repeat(63) + "1", NOW);
        repository.saveSession(session);

        AtomicInteger winners = new AtomicInteger();
        runConcurrently(8, () -> {
            if (repository.revokeSessionIfActive(session.sessionId())) {
                winners.incrementAndGet();
            }
        });

        assertEquals(1, winners.get());
    }

    @Test
    void concurrentRegistrationsOfOneEmailCreateOneAccount() throws Exception {
        String suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        AtomicInteger created = new AtomicInteger();
        AtomicInteger rejected = new AtomicInteger();
        runConcurrently(8, () -> {
            AccountInsert result = repository.insertAccount(
                    account(id("user"), suffix + "@example.test", "race" + suffix + UUID.randomUUID().toString().substring(0, 4)));
            (result == AccountInsert.CREATED ? created : rejected).incrementAndGet();
        });

        assertEquals(1, created.get());
        assertEquals(7, rejected.get());
    }

    @Test
    void guardianApprovalHappensOnceAndSetsTheGuardianOnTheChild() throws Exception {
        AccountRecord child = newAccount();
        AccountRecord guardian = newAccount();
        GuardianLinkRecord link = new GuardianLinkRecord(id("guardian_link"), child.userId(), null, guardian.email(),
                "please approve", "pending", NOW, NOW);
        repository.saveGuardianLink(link);

        assertEquals(link, repository.findGuardianLink(link.id()));
        assertEquals(List.of(link), repository.findGuardianLinksByUser(child.userId()));
        // Not yet linked to the guardian's user id: only the child sees it.
        assertTrue(repository.findGuardianLinksByUser(guardian.userId()).isEmpty());

        AtomicInteger approvals = new AtomicInteger();
        runConcurrently(6, () -> {
            if (repository.approveGuardianLinkIfPending(link.id(), guardian.userId(), NOW.plusSeconds(30)) != null) {
                approvals.incrementAndGet();
            }
        });

        assertEquals(1, approvals.get());
        GuardianLinkRecord approved = repository.findGuardianLink(link.id());
        assertEquals("approved", approved.status());
        assertEquals(guardian.userId(), approved.guardianUserId());
        assertEquals(guardian.userId(), repository.findAccountById(child.userId()).guardianUserId());
        assertEquals(List.of(approved), repository.findGuardianLinksByUser(guardian.userId()));
        assertNull(repository.approveGuardianLinkIfPending(id("guardian_link_missing"), guardian.userId(), NOW));
    }

    @Test
    void trustedDevicesAreUpsertedKeepingCreationTimeAndCanBeUntrusted() {
        AccountRecord account = newAccount();
        TrustedDeviceRecord first = new TrustedDeviceRecord(account.userId(), "pixel-1", "android", "Pixel", true, NOW,
                NOW);
        TrustedDeviceRecord other = new TrustedDeviceRecord(account.userId(), "ipad-1", "ios", "iPad", true,
                NOW.plusSeconds(1), NOW.plusSeconds(1));

        assertEquals(first, repository.upsertTrustedDevice(first));
        repository.upsertTrustedDevice(other);
        TrustedDeviceRecord renamed = repository.upsertTrustedDevice(new TrustedDeviceRecord(account.userId(),
                "pixel-1", "android", "My Pixel", true, NOW.plusSeconds(60), NOW.plusSeconds(60)));

        assertEquals("My Pixel", renamed.deviceName());
        assertEquals(NOW, renamed.createdAt());
        assertEquals(NOW.plusSeconds(60), renamed.updatedAt());
        assertEquals(renamed, repository.findTrustedDevice(account.userId(), "pixel-1"));
        assertEquals(List.of(renamed, other), repository.findTrustedDevicesByUser(account.userId()));
        assertEquals(2, repository.countTrustedDevices(account.userId()));

        TrustedDeviceRecord untrusted = repository.untrustDevice(account.userId(), "pixel-1", NOW.plusSeconds(90));
        assertFalse(untrusted.trusted());
        assertEquals(NOW, untrusted.createdAt());
        assertEquals(1, repository.countTrustedDevices(account.userId()));
        assertNull(repository.untrustDevice(account.userId(), "unknown", NOW));
        assertNull(repository.findTrustedDevice(account.userId(), "unknown"));
    }

    @Test
    void refreshTokensAreNotStoredInPlaintextAndCanBeExchangedOnce() throws Exception {
        String suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        service.createAccount(new AccountCreateRequest(suffix + "@example.test", "flow" + suffix, "strongPass123",
                "Flow", "adult")).await().indefinitely();
        SessionResponse login = service.login(new LoginRequest("flow" + suffix, "strongPass123", "pixel-1"))
                .await().indefinitely();

        // The token itself finds nothing in the store; only its hash does.
        assertNull(repository.findSessionByRefreshTokenHash(login.refreshToken()));
        assertNotNull(jdbcRepository.findSessionById(login.sessionId()));
        assertTrue(service.validate(login.accessToken()).await().indefinitely().valid());

        AtomicInteger exchanged = new AtomicInteger();
        AtomicInteger refused = new AtomicInteger();
        List<SessionResponse> issued = new ArrayList<>();
        runConcurrently(8, () -> {
            try {
                SessionResponse next = service.refresh(new RefreshSessionRequest(login.refreshToken()))
                        .await().indefinitely();
                synchronized (issued) {
                    issued.add(next);
                }
                exchanged.incrementAndGet();
            } catch (ForbiddenException exception) {
                refused.incrementAndGet();
            }
        });

        assertEquals(1, exchanged.get());
        assertEquals(7, refused.get());
        // The old session is revoked, the new one works, and replaying the old token still fails.
        assertFalse(service.validate(login.accessToken()).await().indefinitely().valid());
        assertTrue(service.validate(issued.get(0).accessToken()).await().indefinitely().valid());
        assertThrows(ForbiddenException.class,
                () -> service.refresh(new RefreshSessionRequest(login.refreshToken())).await().indefinitely());
    }

    @Test
    void serviceRegistrationConflictsAndGuardianFlowWorkAgainstTheDatabase() {
        String suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        String childEmail = "child" + suffix + "@example.test";
        String guardianEmail = "guardian" + suffix + "@example.test";
        var child = service.createAccount(new AccountCreateRequest(childEmail, "child" + suffix, "strongPass123",
                "Child", "teen")).await().indefinitely();
        var guardian = service.createAccount(new AccountCreateRequest(guardianEmail, "guard" + suffix, "strongPass123",
                "Guardian", "adult")).await().indefinitely();

        WebApplicationException duplicate = assertThrows(WebApplicationException.class,
                () -> service.createAccount(new AccountCreateRequest(childEmail, "another" + suffix, "strongPass123",
                        "Again", "adult")).await().indefinitely());
        assertEquals(409, duplicate.getResponse().getStatus());

        var link = service.createGuardianLink(new GuardianLinkCreateRequest(child.userId(), guardianEmail, "hello"))
                .await().indefinitely();
        assertEquals(guardian.userId(), link.guardianUserId());
        var approved = service.approveGuardianLink(link.id(), new GuardianLinkApprovalRequest(guardian.userId()))
                .await().indefinitely();
        assertEquals("approved", approved.status());
        assertEquals(guardian.userId(), service.account(child.userId()).await().indefinitely().guardianUserId());

        WebApplicationException again = assertThrows(WebApplicationException.class,
                () -> service.approveGuardianLink(link.id(), new GuardianLinkApprovalRequest(guardian.userId()))
                        .await().indefinitely());
        assertEquals(409, again.getResponse().getStatus());
        assertEquals(1, service.overview(guardian.userId()).await().indefinitely().guardianLinks().size());
    }

    private static void runConcurrently(int threads, ThrowingRunnable task) throws Exception {
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        CountDownLatch start = new CountDownLatch(1);
        List<Future<?>> futures = new ArrayList<>();
        for (int i = 0; i < threads; i++) {
            futures.add(pool.submit(() -> {
                start.await();
                task.run();
                return null;
            }));
        }
        start.countDown();
        for (Future<?> future : futures) {
            future.get();
        }
        pool.shutdown();
    }

    @FunctionalInterface
    private interface ThrowingRunnable {
        void run() throws Exception;
    }
}
