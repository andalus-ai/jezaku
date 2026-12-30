package tech.kayys.jezaku.camera;

import jakarta.inject.Inject;
import jakarta.ws.rs.*;
import jakarta.ws.rs.container.ContainerRequestContext;
import jakarta.ws.rs.core.Context;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import tech.kayys.jezaku.auth.AuthContext;
import tech.kayys.jezaku.auth.AuthenticatedService;
import tech.kayys.jezaku.auth.ServiceScopes;

@Path("/camera/calibration-trust-manifests")
@Consumes(MediaType.APPLICATION_JSON)
@Produces(MediaType.APPLICATION_JSON)
public class CalibrationTrustManifestResource {
    @Context ContainerRequestContext requestContext;
    @Inject CalibrationTrustManifestService service;

    @POST
    public Response publish(CalibrationTrustManifestService.PublishRequest request) {
        AuthContext.requireService(requestContext,
                ServiceScopes.CAMERA_CALIBRATION_TRUST_MANIFEST_PUBLISH);
        var result = service.publish(request, actorId());
        return Response.status(Response.Status.CREATED).entity(result).build();
    }

    @GET
    @Path("/latest")
    public CalibrationTrustManifestService.ManifestPackage latest() {
        AuthContext.requireService(requestContext, ServiceScopes.CAMERA_CALIBRATION_REGISTRY_READ);
        return service.latest();
    }

    @GET
    @Path("/{generation}")
    public CalibrationTrustManifestService.ManifestPackage generation(
            @PathParam("generation") long generation) {
        AuthContext.requireService(requestContext, ServiceScopes.CAMERA_CALIBRATION_REGISTRY_READ);
        return service.generation(generation);
    }

    private String actorId() {
        return AuthContext.service(requestContext).map(AuthenticatedService::name)
                .orElseThrow(() -> new NotAuthorizedException("Authenticated service required"));
    }
}
