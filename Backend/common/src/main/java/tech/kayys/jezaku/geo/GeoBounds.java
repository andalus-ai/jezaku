package tech.kayys.jezaku.geo;

/**
 * A latitude/longitude rectangle used to narrow a database or list scan before an exact distance check.
 *
 * <p>{@link #around} returns a box that contains <em>every</em> point within the radius (haversine distance on the
 * same sphere as {@link GeoMath}), so filtering by the box first and then by exact distance gives exactly the same
 * result as the exact check alone. It may contain a few extra points near the corners. A box whose
 * {@code minLongitude} is greater than its {@code maxLongitude} crosses the antimeridian and covers longitudes from
 * {@code minLongitude} up to 180 and from -180 up to {@code maxLongitude}.
 */
public record GeoBounds(double minLatitude, double maxLatitude, double minLongitude, double maxLongitude) {
    private static final double EARTH_RADIUS_METERS = 6_371_000.0;
    /** Relative and absolute slack so floating point rounding can never cut off a point on the edge. */
    private static final double RELATIVE_MARGIN = 1.000001;
    private static final double ABSOLUTE_MARGIN_DEGREES = 1e-9;

    public GeoBounds {
        if (!Double.isFinite(minLatitude) || !Double.isFinite(maxLatitude)
                || !Double.isFinite(minLongitude) || !Double.isFinite(maxLongitude)
                || minLatitude < -90.0 || maxLatitude > 90.0 || minLatitude > maxLatitude
                || minLongitude < -180.0 || minLongitude > 180.0
                || maxLongitude < -180.0 || maxLongitude > 180.0) {
            throw new IllegalArgumentException("Invalid geographic bounds");
        }
    }

    /** The whole globe. */
    public static GeoBounds world() {
        return new GeoBounds(-90.0, 90.0, -180.0, 180.0);
    }

    /**
     * Bounds containing every point within {@code radiusMeters} of the centre.
     *
     * @throws IllegalArgumentException if the centre is not a valid position or the radius is not a positive
     *                                  finite number
     */
    public static GeoBounds around(double latitude, double longitude, double radiusMeters) {
        if (!Double.isFinite(latitude) || latitude < -90.0 || latitude > 90.0
                || !Double.isFinite(longitude) || longitude < -180.0 || longitude > 180.0
                || !Double.isFinite(radiusMeters) || radiusMeters <= 0.0) {
            throw new IllegalArgumentException("Invalid centre or radius");
        }
        double angularDistance = radiusMeters / EARTH_RADIUS_METERS;
        if (angularDistance >= Math.PI) {
            return world();
        }
        double latitudeDelta = Math.toDegrees(angularDistance) * RELATIVE_MARGIN + ABSOLUTE_MARGIN_DEGREES;
        double minLatitude = Math.max(-90.0, latitude - latitudeDelta);
        double maxLatitude = Math.min(90.0, latitude + latitudeDelta);
        // A circle that reaches a pole contains every longitude.
        if (Math.abs(Math.toRadians(latitude)) + angularDistance >= Math.PI / 2.0) {
            return new GeoBounds(minLatitude, maxLatitude, -180.0, 180.0);
        }
        double longitudeDelta = Math.toDegrees(
                Math.asin(Math.sin(angularDistance) / Math.cos(Math.toRadians(latitude))))
                * RELATIVE_MARGIN + ABSOLUTE_MARGIN_DEGREES;
        if (longitudeDelta >= 180.0) {
            return new GeoBounds(minLatitude, maxLatitude, -180.0, 180.0);
        }
        double minLongitude = longitude - longitudeDelta;
        double maxLongitude = longitude + longitudeDelta;
        if (minLongitude < -180.0) {
            minLongitude += 360.0;
        }
        if (maxLongitude > 180.0) {
            maxLongitude -= 360.0;
        }
        return new GeoBounds(minLatitude, maxLatitude, minLongitude, maxLongitude);
    }

    /** True when the box wraps around the antimeridian (longitude ±180). */
    public boolean crossesAntimeridian() {
        return minLongitude > maxLongitude;
    }

    public boolean contains(double latitude, double longitude) {
        if (latitude < minLatitude || latitude > maxLatitude) {
            return false;
        }
        return crossesAntimeridian()
                ? longitude >= minLongitude || longitude <= maxLongitude
                : longitude >= minLongitude && longitude <= maxLongitude;
    }
}
