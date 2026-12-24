package tech.kayys.jezaku.auth;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.runtime.LaunchMode;
import org.junit.jupiter.api.Test;

import java.util.Optional;

class DemoModeTest {
    private static final String SECRET = "a-production-secret-with-at-least-32-bytes!";
    private static final String OTHER_SECRET = "another-production-secret-with-32-bytes!!";

    @Test
    void aProductionLaunchRequiresAuthenticationByDefault() {
        assertTrue(DemoMode.authRequired(Optional.empty(), LaunchMode.NORMAL, false));
    }

    @Test
    void developmentAndTestLaunchesStayOpen() {
        assertFalse(DemoMode.authRequired(Optional.empty(), LaunchMode.DEVELOPMENT, false));
        assertFalse(DemoMode.authRequired(Optional.empty(), LaunchMode.TEST, false));
    }

    @Test
    void demoModeOpensAProductionLaunch() {
        assertFalse(DemoMode.authRequired(Optional.empty(), LaunchMode.NORMAL, true));
    }

    @Test
    void anExplicitSettingAlwaysWins() {
        assertFalse(DemoMode.authRequired(Optional.of(false), LaunchMode.NORMAL, false));
        assertTrue(DemoMode.authRequired(Optional.of(true), LaunchMode.NORMAL, true));
        assertTrue(DemoMode.authRequired(Optional.of(true), LaunchMode.DEVELOPMENT, false));
    }

    @Test
    void demoModeRefusesToRunNextToAnActiveDatabase() {
        assertThrows(IllegalStateException.class, () -> DemoMode.requireNoRealData(true, Optional.of(true)));
        assertDoesNotThrow(() -> DemoMode.requireNoRealData(true, Optional.of(false)));
        assertDoesNotThrow(() -> DemoMode.requireNoRealData(true, Optional.empty()));
        assertDoesNotThrow(() -> DemoMode.requireNoRealData(false, Optional.of(true)));
    }

    private static AuthStartupCheck check(Boolean required, boolean demo, Boolean datasource, String secret) {
        AuthStartupCheck check = new AuthStartupCheck();
        check.required = Optional.ofNullable(required);
        check.demoMode = demo;
        check.datasourceActive = Optional.ofNullable(datasource);
        check.secret = Optional.ofNullable(secret);
        check.serviceSecret = Optional.empty();
        return check;
    }

    @Test
    void aProductionServiceWithoutASigningSecretRefusesToStart() {
        assertThrows(IllegalStateException.class, () -> check(null, false, null, null).verify(LaunchMode.NORMAL));
        assertThrows(IllegalStateException.class, () -> check(null, false, null, "too-short").verify(LaunchMode.NORMAL));
    }

    @Test
    void aProductionServiceWithASecretStarts() {
        assertDoesNotThrow(() -> check(null, false, null, SECRET).verify(LaunchMode.NORMAL));
    }

    @Test
    void demoModeStartsWithoutSecretsButNotNextToADatabase() {
        assertDoesNotThrow(() -> check(null, true, null, null).verify(LaunchMode.NORMAL));
        assertDoesNotThrow(() -> check(null, true, false, null).verify(LaunchMode.NORMAL));
        assertThrows(IllegalStateException.class, () -> check(null, true, true, null).verify(LaunchMode.NORMAL));
    }

    @Test
    void demoModeDoesNotOverrideAnExplicitRequirement() {
        assertThrows(IllegalStateException.class, () -> check(true, true, null, null).verify(LaunchMode.NORMAL));
        assertDoesNotThrow(() -> check(true, true, null, SECRET).verify(LaunchMode.NORMAL));
    }

    @Test
    void anOperatorCanStillSwitchAuthOffExplicitly() {
        assertDoesNotThrow(() -> check(false, false, null, null).verify(LaunchMode.NORMAL));
    }

    @Test
    void developmentNeedsNoSecrets() {
        assertDoesNotThrow(() -> check(null, false, null, null).verify(LaunchMode.DEVELOPMENT));
    }

    @Test
    void theServiceSecretMustDifferFromTheJwtSecret() {
        AuthStartupCheck same = check(null, false, null, SECRET);
        same.serviceSecret = Optional.of(SECRET);
        assertThrows(IllegalStateException.class, () -> same.verify(LaunchMode.NORMAL));

        AuthStartupCheck different = check(null, false, null, SECRET);
        different.serviceSecret = Optional.of(OTHER_SECRET);
        assertDoesNotThrow(() -> different.verify(LaunchMode.NORMAL));
    }
}
