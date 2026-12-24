package tech.kayys.jezaku.auth;

import io.quarkus.runtime.LaunchMode;

import java.util.Optional;

/**
 * The one place that decides the safe defaults of a running service.
 *
 * <p>A normal (production) launch is secure by default: authentication is required. Development and test launches
 * stay open so local work and the automated tests need no tokens. {@code jezaku.demo-mode=true}
 * ({@code JEZAKU_DEMO_MODE}) is the explicit, visible way to run a production build open for an AR or UI
 * demonstration. An explicit {@code jezaku.auth.required} always wins over these defaults.
 *
 * <p>Demo mode is for throwaway data only, so it refuses to start next to a database the operator switched on.
 */
public final class DemoMode {
    public static final String PROPERTY = "jezaku.demo-mode";
    public static final String RESPONSE_HEADER = "X-Jezaku-Demo-Mode";

    private DemoMode() {
    }

    /** Effective value of {@code jezaku.auth.required}. */
    public static boolean authRequired(Optional<Boolean> explicit, LaunchMode launchMode, boolean demoMode) {
        if (explicit != null && explicit.isPresent()) {
            return explicit.get();
        }
        return launchMode == LaunchMode.NORMAL && !demoMode;
    }

    /**
     * Demo data lives in process memory and is open to anyone who can reach the service, so it must never share a
     * process with a real database. Only an explicitly activated datasource counts.
     *
     * @throws IllegalStateException when demo mode is on together with an active datasource
     */
    public static void requireNoRealData(boolean demoMode, Optional<Boolean> datasourceActive) {
        if (demoMode && datasourceActive != null && datasourceActive.orElse(false)) {
            throw new IllegalStateException(
                    PROPERTY + "=true cannot be combined with an active database (quarkus.datasource.active=true): "
                            + "demo mode serves data without authentication. Turn one of them off.");
        }
    }
}
