package tech.kayys.jezaku.auth;

import jakarta.ws.rs.container.ContainerRequestContext;
import jakarta.ws.rs.container.ContainerResponseContext;
import jakarta.ws.rs.container.ContainerResponseFilter;
import jakarta.ws.rs.ext.Provider;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/** Marks every response of a service running in demo mode, so clients can show a banner and operators can see it. */
@Provider
public class DemoModeResponseFilter implements ContainerResponseFilter {
    @ConfigProperty(name = DemoMode.PROPERTY, defaultValue = "false")
    boolean demoMode;

    @Override
    public void filter(ContainerRequestContext request, ContainerResponseContext response) {
        if (demoMode) {
            response.getHeaders().putSingle(DemoMode.RESPONSE_HEADER, "true");
        }
    }
}
