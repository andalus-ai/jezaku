package tech.kayys.jezaku.auth;

import io.quarkus.runtime.LaunchMode;
import io.quarkus.runtime.StartupEvent;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.event.Observes;
import org.eclipse.microprofile.config.inject.ConfigProperty;
import org.jboss.logging.Logger;

import java.util.Optional;

/**
 * Validates the authentication settings when the service starts, so a production service without a signing
 * secret refuses to start instead of failing its first request, and says loudly when it runs open for a demo.
 */
@ApplicationScoped
class AuthStartupCheck {
    private static final Logger LOG = Logger.getLogger(AuthStartupCheck.class);

    @ConfigProperty(name = "jezaku.auth.required")
    Optional<Boolean> required;

    @ConfigProperty(name = DemoMode.PROPERTY, defaultValue = "false")
    boolean demoMode;

    @ConfigProperty(name = "quarkus.datasource.active")
    Optional<Boolean> datasourceActive;

    @ConfigProperty(name = "jezaku.auth.jwt-secret")
    Optional<String> secret;

    @ConfigProperty(name = "jezaku.auth.service-secret")
    Optional<String> serviceSecret;

    void onStart(@Observes StartupEvent event) {
        verify(LaunchMode.current());
    }

    void verify(LaunchMode launchMode) {
        DemoMode.requireNoRealData(demoMode, datasourceActive);
        boolean authRequired = DemoMode.authRequired(required, launchMode, demoMode);
        // Constructing the policy checks the secrets: required needs a long enough JWT secret, the service secret
        // must be long enough and differ from it.
        new AuthPolicy(authRequired, secret.orElse(null), serviceSecret.orElse(null), null);
        if (demoMode) {
            LOG.warn("DEMO MODE is on: " + (authRequired
                    ? "authentication is still required because jezaku.auth.required=true was set explicitly."
                    : "this service accepts requests without authentication. Use it for AR/UI demonstrations "
                            + "with throwaway data only."));
        } else if (!authRequired && launchMode == LaunchMode.NORMAL) {
            LOG.warn("Authentication is switched off (jezaku.auth.required=false) in a production launch.");
        }
    }
}
