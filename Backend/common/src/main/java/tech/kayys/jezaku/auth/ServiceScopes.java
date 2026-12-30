package tech.kayys.jezaku.auth;

/**
 * Scopes a service token can carry. A service is granted only the scopes it needs, so a compromised or misconfigured
 * service cannot call endpoints that belong to another integration.
 */
public final class ServiceScopes {
    /** Act for a user the service names (for example camera reading a viewer's minimap). Without this a service
     *  cannot pass a per-user ownership check. */
    public static final String ACT_FOR_USER = "user:act";
    /** Ask the social graph who may see content ({@code /social/audience/*}, {@code /relationships/*}). */
    public static final String SOCIAL_AUDIENCE = "social:audience";
    /** Push media snapshots and lifecycle events into memory. */
    public static final String MEMORY_MEDIA_SYNC = "memory:media-sync";
    /** Look up facts about a memory (such as its owner) on behalf of another service. */
    public static final String MEMORY_READ = "memory:read";
    /** Evaluate spatial policy before a service publishes or renders a location-bound object. */
    public static final String SPATIAL_POLICY_EVALUATE = "spatial:policy-evaluate";
    /** Read ordered spatial policy invalidation events after a consumer's last revision. */
    public static final String SPATIAL_POLICY_CHANGES_READ = "spatial:policy-changes-read";
    /** Verify that a Media asset belongs to the authenticated merchant actor and is eligible as evidence. */
    public static final String COMMERCE_MEDIA_OWNERSHIP = "commerce:media-ownership";
    /** Read the media moderation queue (for the operator console's gateway). A user token never reaches it. */
    public static final String MEDIA_MODERATION_READ = "media:moderation-read";
    /** Approve or reject a media item ({@code PUT /media/{id}/moderation}). Operator tooling only: a user token never
     *  reaches it, so nobody can approve their own upload. */
    public static final String MEDIA_MODERATE = "media:moderate";
    /** Hand a delivery to the notification service. */
    public static final String NOTIFICATION_INTAKE = "notification:intake";

    /** Publish or revoke signed, independently reviewed calibration profiles. */
    public static final String CAMERA_CALIBRATION_REGISTRY_PUBLISH = "camera:calibration-registry-publish";
    /** Resolve exact-identity active calibration profiles. */
    public static final String CAMERA_CALIBRATION_REGISTRY_READ = "camera:calibration-registry-read";

    /** Publish offline-root-signed calibration trust manifests. */
    public static final String CAMERA_CALIBRATION_TRUST_MANIFEST_PUBLISH = "camera:calibration-trust-manifest-publish";

    private ServiceScopes() {
    }
}
