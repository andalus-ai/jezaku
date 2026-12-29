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

import java.time.Instant;
import jakarta.ws.rs.DefaultValue;

@Path("/camera/calibration-profiles")
@Consumes(MediaType.APPLICATION_JSON)
@Produces(MediaType.APPLICATION_JSON)
public class CalibrationProfileResource {
    @Context ContainerRequestContext requestContext;
    @Inject CalibrationProfileService service;

    @POST
    public Response publish(CalibrationProfileService.PublishRequest request) {
        AuthContext.requireService(requestContext, ServiceScopes.CAMERA_CALIBRATION_REGISTRY_PUBLISH);
        var result = service.publish(request, actorId());
        return Response.status(Response.Status.CREATED).entity(result).build();
    }

    @GET
    @Path("/resolve")
    public CalibrationProfileService.ProfilePackage resolve(
            @QueryParam("platformId") String platformId,
            @QueryParam("deviceModelId") String deviceModelId,
            @QueryParam("cameraId") String cameraId,
            @QueryParam("lensId") String lensId,
            @QueryParam("sensorFrameId") String sensorFrameId,
            @QueryParam("cameraFrameId") String cameraFrameId,
            @QueryParam("imageGeometryFingerprint") String imageGeometryFingerprint,
            @QueryParam("maxCalibrationAgeSeconds") @DefaultValue("2592000") long maxCalibrationAgeSeconds) {
        AuthContext.requireService(requestContext, ServiceScopes.CAMERA_CALIBRATION_REGISTRY_READ);
        return service.resolve(new CalibrationProfileService.ExactIdentity(platformId, deviceModelId,
                cameraId, lensId, sensorFrameId, cameraFrameId, imageGeometryFingerprint),
                Instant.now(), maxCalibrationAgeSeconds);
    }

    @POST
    @Path("/{profileId}/versions/{version}/revoke")
    public CalibrationProfileService.RegistryResult revoke(@PathParam("profileId") String profileId,
            @PathParam("version") int version, CalibrationProfileService.RevokeRequest request) {
        AuthContext.requireService(requestContext, ServiceScopes.CAMERA_CALIBRATION_REGISTRY_PUBLISH);
        return service.revoke(profileId, version, request, actorId());
    }

    @GET
    @Path("/sync")
    public CalibrationProfileService.SyncPage sync(
            @QueryParam("afterSequence") @DefaultValue("0") long afterSequence,
            @QueryParam("limit") @DefaultValue("100") int limit) {
        AuthContext.requireService(requestContext, ServiceScopes.CAMERA_CALIBRATION_REGISTRY_READ);
        return service.sync(afterSequence, limit);
    }

    @GET
    @Path("/{profileId}/versions/{version}/history")
    public java.util.List<CalibrationProfileService.RegistryEvent> history(
            @PathParam("profileId") String profileId, @PathParam("version") int version) {
        AuthContext.requireService(requestContext, ServiceScopes.CAMERA_CALIBRATION_REGISTRY_READ);
        return service.history(profileId, version);
    }

    private String actorId() {
        return AuthContext.service(requestContext).map(AuthenticatedService::name)
                .orElseThrow(() -> new NotAuthorizedException("Authenticated service required"));
    }
}
