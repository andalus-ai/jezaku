package tech.kayys.jezaku.spatial;

import tech.kayys.jezaku.auth.CallerAwareResource;
import io.smallrye.mutiny.Uni;
import io.smallrye.common.annotation.Blocking;
import jakarta.inject.Inject;
import jakarta.ws.rs.Consumes;
import jakarta.ws.rs.DefaultValue;
import jakarta.ws.rs.GET;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.QueryParam;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import tech.kayys.jezaku.spatial.SpatialDtos.AnchorCreateRequest;
import tech.kayys.jezaku.spatial.SpatialDtos.AnchorResponse;

import java.net.URI;
import java.util.List;

@Path("/spatial/anchors")
@Produces(MediaType.APPLICATION_JSON)
@Consumes(MediaType.APPLICATION_JSON)
@Blocking
public class AnchorResource extends CallerAwareResource {
    @Inject
    SpatialService service;

    @GET
    @Path("/nearby")
    public Uni<List<AnchorResponse>> nearbyAnchors(
            @QueryParam("lat") double latitude,
            @QueryParam("lng") double longitude,
            @DefaultValue("100") @QueryParam("radiusMeters") double radiusMeters) {
        // Private and friends-only anchors are visible to their owner alone; anonymous callers see public ones.
        return service.nearbyAnchors(latitude, longitude, radiusMeters, viewer(null));
    }

    @POST
    public Uni<Response> createAnchor(AnchorCreateRequest request) {
        self(request == null ? null : request.ownerId());
        return service.createAnchor(request)
                .map(anchor -> Response
                        .created(URI.create("/spatial/anchors/" + anchor.id()))
                        .entity(anchor)
                        .build());
    }
}
