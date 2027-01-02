package tech.kayys.jezaku.identity;

import io.smallrye.mutiny.Uni;
import io.smallrye.mutiny.infrastructure.Infrastructure;
import jakarta.annotation.PostConstruct;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.ws.rs.BadRequestException;
import jakarta.ws.rs.ForbiddenException;
import jakarta.ws.rs.NotFoundException;
import jakarta.ws.rs.WebApplicationException;
import jakarta.ws.rs.core.Response;
import tech.kayys.jezaku.identity.IdentityDtos.AccountCreateRequest;
import tech.kayys.jezaku.identity.IdentityDtos.AccountResponse;
import tech.kayys.jezaku.identity.IdentityDtos.GuardianLinkApprovalRequest;
import tech.kayys.jezaku.identity.IdentityDtos.GuardianLinkCreateRequest;
import tech.kayys.jezaku.identity.IdentityDtos.GuardianLinkResponse;
import tech.kayys.jezaku.identity.IdentityDtos.IdentityOverviewResponse;
import tech.kayys.jezaku.identity.IdentityDtos.LoginRequest;
import tech.kayys.jezaku.identity.IdentityDtos.RefreshSessionRequest;
import tech.kayys.jezaku.identity.IdentityDtos.SessionResponse;
import tech.kayys.jezaku.identity.IdentityDtos.SessionValidationResponse;
import tech.kayys.jezaku.identity.IdentityDtos.TrustedDeviceRequest;
import tech.kayys.jezaku.identity.IdentityDtos.TrustedDeviceResponse;

import org.eclipse.microprofile.config.inject.ConfigProperty;
import tech.kayys.jezaku.auth.JwtTokens;

import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.HexFormat;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Supplier;

import static tech.kayys.jezaku.taxonomy.JezakuChoices.AGE_BANDS;
import static tech.kayys.jezaku.taxonomy.JezakuChoices.PLATFORMS;
import static tech.kayys.jezaku.taxonomy.JezakuWorkflowChoices.ACCOUNT_STATUSES;
import static tech.kayys.jezaku.validation.TextParams.optionalChoice;
import static tech.kayys.jezaku.validation.TextParams.optionalTrim;
import static tech.kayys.jezaku.validation.TextParams.requireChoice;
import static tech.kayys.jezaku.validation.TextParams.requireText;
import static tech.kayys.jezaku.validation.TextParams.requireTextMaxLength;

@ApplicationScoped
public class IdentityService {
    private static final SecureRandom SECURE_RANDOM = new SecureRandom();
    private static final long ACCESS_TOKEN_MINUTES = 15;
    private static final long REFRESH_TOKEN_DAYS = 30;
    private static final int MAX_EMAIL = 320;
    private static final int MAX_USERNAME = 64;
    private static final int MAX_NAME = 200;
    private static final int MAX_NOTE = 1000;

    /** Sessions listed per user: newest first, older ones are not shown. */
    private static final int SESSION_LIST_LIMIT = 100;

    @Inject
    IdentityRepository repository;

    @ConfigProperty(name = "jezaku.auth.jwt-secret")
    Optional<String> jwtSecret;

    @ConfigProperty(name = "jezaku.identity.seed.enabled", defaultValue = "true")
    boolean seedEnabled;

    @PostConstruct
    void init() {
        byte[] secret = secret();
        if (secret.length < JwtTokens.MIN_SECRET_BYTES) {
            throw new IllegalStateException(
                    "jezaku.auth.jwt-secret must be set to at least " + JwtTokens.MIN_SECRET_BYTES + " bytes");
        }
        if (seedEnabled) {
            seed();
        }
    }

    private byte[] secret() {
        return jwtSecret.orElse("").getBytes(StandardCharsets.UTF_8);
    }

    public Uni<AccountResponse> createAccount(AccountCreateRequest request) {
        return work(() -> {
            validateCreate(request);
            String email = normalizeEmail(request.email());
            String username = normalizeUsername(request.username());
            Instant now = now();
            AccountRecord account = new AccountRecord(
                    "user_" + UUID.randomUUID(),
                    email,
                    username,
                    hashPassword(request.password()),
                    limited(optionalTrim(request.displayName(), username), "displayName", MAX_NAME),
                    normalizeAgeBand(request.ageBand()),
                    "active",
                    false,
                    null,
                    now,
                    now);
            // The store decides: two concurrent registrations of one email or username cannot both succeed.
            switch (repository.insertAccount(account)) {
                case EMAIL_TAKEN -> throw conflict("Email is already registered");
                case USERNAME_TAKEN -> throw conflict("Username is already registered");
                case CREATED -> { }
            }
            return toResponse(account);
        });
    }

    public Uni<AccountResponse> account(String userId) {
        return work(() -> toResponse(requireAccount(userId)));
    }

    public Uni<AccountResponse> updateStatus(String userId, String status) {
        return work(() -> {
            String normalizedUserId = requireText(userId, "userId");
            AccountRecord updated = repository.updateAccountStatus(normalizedUserId, normalizeStatus(status), now());
            if (updated == null) {
                throw new NotFoundException("Account not found: " + normalizedUserId);
            }
            return toResponse(updated);
        });
    }

    public Uni<SessionResponse> login(LoginRequest request) {
        return work(() -> {
            if (request == null) {
                throw new BadRequestException("Request body is required");
            }
            String identifier = requireText(request.identifier(), "identifier").toLowerCase(Locale.ROOT);
            AccountRecord account = lookupAccount(identifier);
            if (account == null) {
                // Spend comparable time so unknown identifiers are not distinguishable by latency.
                PasswordHasher.verifyAgainstDummy(request.password());
                throw new ForbiddenException("Invalid credentials");
            }
            if (!verifyPassword(request.password(), account.password())) {
                throw new ForbiddenException("Invalid credentials");
            }
            if (!"active".equals(account.status())) {
                throw new ForbiddenException("Account is " + account.status());
            }
            if (passwordNeedsUpgrade(account.password())) {
                repository.updateAccountPassword(account.userId(), hashPassword(request.password()), now());
            }
            return createSession(account.userId(),
                    limited(optionalTrim(request.deviceId(), ""), "deviceId", MAX_NAME));
        });
    }

    public Uni<SessionResponse> refresh(RefreshSessionRequest request) {
        return work(() -> {
            if (request == null) {
                throw new BadRequestException("Request body is required");
            }
            String refreshToken = requireText(request.refreshToken(), "refreshToken");
            SessionRecord current = repository.findSessionByRefreshTokenHash(hash(refreshToken));
            if (current == null || current.revoked()) {
                throw new ForbiddenException("Refresh token is invalid");
            }
            if (current.refreshExpiresAt().isBefore(Instant.now())) {
                repository.revokeSessionIfActive(current.sessionId());
                throw new ForbiddenException("Refresh token expired");
            }
            // A refresh token is good for one exchange: only the request that revokes the session may issue the
            // next one, so concurrent requests with the same token cannot both succeed.
            if (!repository.revokeSessionIfActive(current.sessionId())) {
                throw new ForbiddenException("Refresh token is invalid");
            }
            return createSession(current.userId(), current.deviceId());
        });
    }

    public Uni<SessionValidationResponse> validate(String accessToken) {
        return work(() -> {
            String token = requireText(accessToken, "accessToken");
            SessionRecord session = sessionByAccessToken(token);
            if (session == null) {
                return new SessionValidationResponse(false, null, null, null, "not_found");
            }
            if (session.revoked()) {
                return new SessionValidationResponse(false, session.userId(), session.sessionId(), session.expiresAt(), "revoked");
            }
            if (session.expiresAt().isBefore(Instant.now())) {
                return new SessionValidationResponse(false, session.userId(), session.sessionId(), session.expiresAt(), "expired");
            }
            AccountRecord account = repository.findAccountById(session.userId());
            if (account == null || !"active".equals(account.status())) {
                return new SessionValidationResponse(false, session.userId(), session.sessionId(), session.expiresAt(), "account_inactive");
            }
            return new SessionValidationResponse(true, session.userId(), session.sessionId(), session.expiresAt(), "active");
        });
    }

    public Uni<List<SessionResponse>> sessions(String userId) {
        return work(() -> {
            String normalizedUserId = requireText(userId, "userId");
            return repository.findSessionsByUser(normalizedUserId, SESSION_LIST_LIMIT).stream()
                    .map(this::toListing)
                    .toList();
        });
    }

    public Uni<Void> revoke(String userId, String sessionId) {
        return work(() -> {
            String normalizedUserId = requireText(userId, "userId");
            SessionRecord session = repository.findSessionById(requireText(sessionId, "sessionId"));
            if (session == null || !session.userId().equals(normalizedUserId)) {
                throw new NotFoundException("Session not found: " + sessionId);
            }
            repository.revokeSessionIfActive(session.sessionId());
            return null;
        });
    }

    public Uni<GuardianLinkResponse> createGuardianLink(GuardianLinkCreateRequest request) {
        return work(() -> {
            if (request == null) {
                throw new BadRequestException("Request body is required");
            }
            AccountRecord child = requireAccount(request.childUserId());
            String guardianEmail = normalizeEmail(request.guardianEmail());
            AccountRecord guardianAccount = repository.findAccountByEmail(guardianEmail);
            String guardianUserId = guardianAccount == null ? null : guardianAccount.userId();
            Instant now = now();
            GuardianLinkRecord link = new GuardianLinkRecord(
                    "guardian_link_" + UUID.randomUUID(),
                    child.userId(),
                    guardianUserId,
                    guardianEmail,
                    limited(optionalTrim(request.note(), ""), "note", MAX_NOTE),
                    "pending",
                    now,
                    now);
            repository.saveGuardianLink(link);
            return toResponse(link);
        });
    }

    public Uni<GuardianLinkResponse> approveGuardianLink(String linkId, GuardianLinkApprovalRequest request) {
        return work(() -> {
            if (request == null) {
                throw new BadRequestException("Request body is required");
            }
            GuardianLinkRecord link = requireGuardianLink(linkId);
            if (!"pending".equals(link.status())) {
                throw conflict("Guardian link is already " + link.status());
            }
            AccountRecord guardian = requireAccount(request.guardianUserId());
            if (link.guardianUserId() != null && !link.guardianUserId().equals(guardian.userId())) {
                throw new ForbiddenException("Only the invited guardian can approve this link");
            }
            // Approval and the guardian on the child's account change together, and only while still pending.
            GuardianLinkRecord approved = repository.approveGuardianLinkIfPending(link.id(), guardian.userId(), now());
            if (approved == null) {
                GuardianLinkRecord latest = requireGuardianLink(linkId);
                throw conflict("Guardian link is already " + latest.status());
            }
            return toResponse(approved);
        });
    }

    public Uni<List<GuardianLinkResponse>> guardianLinks(String userId) {
        return work(() -> {
            String normalizedUserId = requireText(userId, "userId");
            return repository.findGuardianLinksByUser(normalizedUserId).stream()
                    .map(this::toResponse)
                    .toList();
        });
    }

    public Uni<TrustedDeviceResponse> trustDevice(TrustedDeviceRequest request) {
        return work(() -> {
            if (request == null) {
                throw new BadRequestException("Request body is required");
            }
            String userId = requireAccount(request.userId()).userId();
            String deviceId = requireTextMaxLength(request.deviceId(), "deviceId", MAX_NAME);
            String platform = normalizePlatform(request.platform());
            Instant now = now();
            // Inserts, or updates an existing device and keeps its creation time.
            return toResponse(repository.upsertTrustedDevice(new TrustedDeviceRecord(
                    userId,
                    deviceId,
                    platform,
                    limited(optionalTrim(request.deviceName(), platform), "deviceName", MAX_NAME),
                    true,
                    now,
                    now)));
        });
    }

    public Uni<List<TrustedDeviceResponse>> trustedDevices(String userId) {
        return work(() -> {
            String normalizedUserId = requireText(userId, "userId");
            return repository.findTrustedDevicesByUser(normalizedUserId).stream()
                    .map(this::toResponse)
                    .toList();
        });
    }

    public Uni<Void> untrustDevice(String userId, String deviceId) {
        return work(() -> {
            TrustedDeviceRecord device = repository.untrustDevice(
                    requireText(userId, "userId"), requireText(deviceId, "deviceId"), now());
            if (device == null) {
                throw new NotFoundException("Trusted device not found: " + deviceId);
            }
            return null;
        });
    }

    public Uni<IdentityOverviewResponse> overview(String userId) {
        return work(() -> {
            String normalizedUserId = requireText(userId, "userId");
            int activeSessions = repository.countActiveSessions(normalizedUserId, Instant.now());
            int trustedDeviceCount = repository.countTrustedDevices(normalizedUserId);
            List<GuardianLinkResponse> links = repository.findGuardianLinksByUser(normalizedUserId).stream()
                    .map(this::toResponse)
                    .toList();
            int pendingLinks = (int) links.stream()
                    .filter(link -> "pending".equals(link.status()))
                    .count();
            return new IdentityOverviewResponse(normalizedUserId, activeSessions, trustedDeviceCount, pendingLinks, links);
        });
    }

    private void seed() {
        // Development and test fixtures only; production sets jezaku.identity.seed.enabled=false. Idempotent, so a
        // restart against a database that already holds the fixtures does not fail.
        String seedHash = hashPassword("jezakuPass123");
        AccountRecord current = seedAccount("user_current", "alya@example.test", "alya", "Alya Pathmaker", "adult", null, seedHash);
        AccountRecord guardian = seedAccount("guardian_1", "guardian@example.test", "guardian1", "Nara Guardian", "adult", null, seedHash);
        AccountRecord teen = seedAccount("teen_explorer", "nara@example.test", "nara", "Nara Explorer", "teen", guardian.userId(), seedHash);
        repository.insertAccount(current);
        repository.insertAccount(guardian);
        repository.insertAccount(teen);
        Instant now = now();
        repository.upsertTrustedDevice(new TrustedDeviceRecord(current.userId(), "seed-device", "android", "Pixel Camera",
                true, now.minusSeconds(3_600), now.minusSeconds(900)));
    }

    private AccountRecord seedAccount(
            String userId,
            String email,
            String username,
            String displayName,
            String ageBand,
            String guardianUserId,
            String passwordHash) {
        Instant now = now();
        return new AccountRecord(userId, email, username, passwordHash, displayName, ageBand,
                "active", true, guardianUserId, now.minusSeconds(7_200), now.minusSeconds(600));
    }

    /** Creates and stores a session and returns it with its tokens; the tokens exist only in this response. */
    private SessionResponse createSession(String userId, String deviceId) {
        Instant now = Instant.now().truncatedTo(ChronoUnit.SECONDS);
        String sessionId = "session_" + UUID.randomUUID();
        Instant expiresAt = now.plus(ACCESS_TOKEN_MINUTES, ChronoUnit.MINUTES);
        String accessToken = JwtTokens.issue(secret(), new JwtTokens.Claims(userId, sessionId, now, expiresAt));
        String refreshToken = token("refresh");
        SessionRecord session = new SessionRecord(
                sessionId,
                userId,
                hash(refreshToken),
                deviceId,
                now,
                expiresAt,
                now.plus(REFRESH_TOKEN_DAYS, ChronoUnit.DAYS),
                false);
        repository.saveSession(session);
        return new SessionResponse(sessionId, userId, accessToken, refreshToken, deviceId, now, expiresAt, false);
    }

    /** Verifies the signed token first, then returns the live session it names (so revocation still applies here). */
    private SessionRecord sessionByAccessToken(String accessToken) {
        Optional<JwtTokens.Claims> claims = JwtTokens.verify(secret(), accessToken, Instant.now());
        if (claims.isEmpty()) {
            return null;
        }
        SessionRecord session = repository.findSessionById(claims.get().sessionId());
        return session != null && session.userId().equals(claims.get().userId()) ? session : null;
    }

    private AccountRecord lookupAccount(String identifier) {
        return identifier.contains("@") ? repository.findAccountByEmail(identifier)
                : repository.findAccountByUsername(identifier);
    }

    private AccountRecord requireAccount(String userId) {
        String normalizedUserId = requireText(userId, "userId");
        AccountRecord account = repository.findAccountById(normalizedUserId);
        if (account == null) {
            throw new NotFoundException("Account not found: " + normalizedUserId);
        }
        return account;
    }

    private GuardianLinkRecord requireGuardianLink(String linkId) {
        String normalizedLinkId = requireText(linkId, "linkId");
        GuardianLinkRecord link = repository.findGuardianLink(normalizedLinkId);
        if (link == null) {
            throw new NotFoundException("Guardian link not found: " + normalizedLinkId);
        }
        return link;
    }

    private void validateCreate(AccountCreateRequest request) {
        if (request == null) {
            throw new BadRequestException("Request body is required");
        }
        normalizeEmail(request.email());
        normalizeUsername(request.username());
        String password = requireText(request.password(), "password");
        if (password.length() < 8) {
            throw new BadRequestException("password must contain at least 8 characters");
        }
        normalizeAgeBand(request.ageBand());
    }

    private AccountResponse toResponse(AccountRecord account) {
        return new AccountResponse(account.userId(), account.email(), account.username(), account.displayName(),
                account.ageBand(), account.status(), account.emailVerified(), account.guardianUserId(),
                account.createdAt(), account.updatedAt());
    }

    /** Session listings never include credentials; those are only returned when the session is created. */
    private SessionResponse toListing(SessionRecord session) {
        return new SessionResponse(session.sessionId(), session.userId(), null, null,
                session.deviceId(), session.issuedAt(), session.expiresAt(), session.revoked());
    }

    private GuardianLinkResponse toResponse(GuardianLinkRecord link) {
        return new GuardianLinkResponse(link.id(), link.childUserId(), link.guardianUserId(), link.guardianEmail(),
                link.note(), link.status(), link.createdAt(), link.updatedAt());
    }

    private TrustedDeviceResponse toResponse(TrustedDeviceRecord device) {
        return new TrustedDeviceResponse(device.userId(), device.deviceId(), device.platform(), device.deviceName(),
                device.trusted(), device.createdAt(), device.updatedAt());
    }

    private String hashPassword(String password) {
        return PasswordHasher.hash(password);
    }

    private boolean verifyPassword(String password, String encoded) {
        return PasswordHasher.verify(password, encoded);
    }

    private boolean passwordNeedsUpgrade(String encoded) {
        return PasswordHasher.needsUpgrade(encoded);
    }

    private String token(String prefix) {
        byte[] random = new byte[32];
        SECURE_RANDOM.nextBytes(random);
        return prefix + "_" + HexFormat.of().formatHex(random);
    }

    private String normalizeEmail(String value) {
        String email = requireText(value, "email").toLowerCase(Locale.ROOT);
        if (!email.contains("@") || email.startsWith("@") || email.endsWith("@")) {
            throw new BadRequestException("email is invalid");
        }
        return limited(email, "email", MAX_EMAIL);
    }

    private String normalizeUsername(String value) {
        String username = requireText(value, "username").toLowerCase(Locale.ROOT).replaceAll("[^a-z0-9_.]", "");
        if (username.length() < 3) {
            throw new BadRequestException("username must contain at least 3 valid characters");
        }
        return limited(username, "username", MAX_USERNAME);
    }

    private String normalizeAgeBand(String value) {
        return optionalChoice(value, "unknown", AGE_BANDS, "ageBand", "ageBand must be adult, teen, child, or unknown");
    }

    private String normalizeStatus(String value) {
        return requireChoice(value, ACCOUNT_STATUSES, "status", "status must be active, suspended, or deleted");
    }

    private String normalizePlatform(String value) {
        return requireChoice(value, PLATFORMS, "platform", "platform must be ios, android, web, or macos");
    }

    /** SHA-256 of a random token: tokens have 256 bits of entropy, so no salt or stretching is needed. */
    private static String hash(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 is not available", exception);
        }
    }

    /** Timestamps stored in the database have microsecond precision; use the same here so values compare equal. */
    private static Instant now() {
        return Instant.now().truncatedTo(ChronoUnit.MICROS);
    }

    private static String limited(String value, String field, int maxLength) {
        if (value.length() > maxLength) {
            throw new BadRequestException(field + " must contain at most " + maxLength + " characters");
        }
        return value;
    }

    private WebApplicationException conflict(String message) {
        return new WebApplicationException(message, Response.Status.CONFLICT);
    }

    private <T> Uni<T> work(Supplier<T> supplier) {
        return Uni.createFrom().item(supplier).runSubscriptionOn(Infrastructure.getDefaultWorkerPool());
    }
}
