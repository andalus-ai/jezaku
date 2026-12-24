package tech.kayys.jezaku.geo;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.Test;

import java.util.Random;

class GeoBoundsTest {
    @Test
    void aSmallCircleGivesASmallBoxAroundTheCentre() {
        GeoBounds bounds = GeoBounds.around(-6.8801, 107.6111, 1_000.0);

        assertTrue(bounds.contains(-6.8801, 107.6111));
        assertFalse(bounds.crossesAntimeridian());
        // 1 km is about 0.009 degrees of latitude.
        assertEquals(0.009, bounds.maxLatitude() - -6.8801, 0.0005);
        assertEquals(0.009, -6.8801 - bounds.minLatitude(), 0.0005);
        assertFalse(bounds.contains(-6.8801 + 0.02, 107.6111));
        assertFalse(bounds.contains(-6.8801, 107.6111 + 0.02));
    }

    @Test
    void theBoxIsWiderInLongitudeTheCloserTheCentreIsToAPole() {
        GeoBounds equator = GeoBounds.around(0.0, 0.0, 1_000.0);
        GeoBounds north = GeoBounds.around(60.0, 0.0, 1_000.0);

        assertTrue(north.maxLongitude() > equator.maxLongitude() * 1.9);
    }

    @Test
    void aCircleOverTheAntimeridianWrapsAround() {
        GeoBounds bounds = GeoBounds.around(0.0, 179.999, 1_000.0);

        assertTrue(bounds.crossesAntimeridian());
        assertTrue(bounds.contains(0.0, 179.999));
        assertTrue(bounds.contains(0.0, -179.999));
        assertTrue(bounds.contains(0.0, 180.0));
        assertTrue(bounds.contains(0.0, -180.0));
        assertFalse(bounds.contains(0.0, 0.0));
        assertFalse(bounds.contains(0.0, 179.9));

        GeoBounds west = GeoBounds.around(0.0, -179.999, 1_000.0);
        assertTrue(west.crossesAntimeridian());
        assertTrue(west.contains(0.0, 179.999));
    }

    @Test
    void aCircleReachingAPoleCoversEveryLongitude() {
        GeoBounds bounds = GeoBounds.around(89.999, 10.0, 1_000.0);

        assertEquals(-180.0, bounds.minLongitude());
        assertEquals(180.0, bounds.maxLongitude());
        assertEquals(90.0, bounds.maxLatitude());
        assertTrue(bounds.contains(89.9995, -170.0));
    }

    @Test
    void hugeRadiiFallBackToTheWholeGlobe() {
        assertEquals(GeoBounds.world(), GeoBounds.around(10.0, 20.0, 30_000_000.0));
    }

    @Test
    void invalidInputIsRejected() {
        assertThrows(IllegalArgumentException.class, () -> GeoBounds.around(91.0, 0.0, 10.0));
        assertThrows(IllegalArgumentException.class, () -> GeoBounds.around(0.0, 181.0, 10.0));
        assertThrows(IllegalArgumentException.class, () -> GeoBounds.around(0.0, 0.0, 0.0));
        assertThrows(IllegalArgumentException.class, () -> GeoBounds.around(0.0, 0.0, -5.0));
        assertThrows(IllegalArgumentException.class, () -> GeoBounds.around(Double.NaN, 0.0, 5.0));
        assertThrows(IllegalArgumentException.class, () -> GeoBounds.around(0.0, 0.0, Double.POSITIVE_INFINITY));
        assertThrows(IllegalArgumentException.class, () -> new GeoBounds(10.0, 5.0, 0.0, 1.0));
    }

    /**
     * The property the services rely on: every point within the radius is inside the box, so prefiltering by the
     * box never changes the exact result. Points are generated on the edge of the circle, at both poles' edges,
     * across the antimeridian and for large radii, where a naive box fails.
     */
    @Test
    void everyPointWithinTheRadiusIsInsideTheBox() {
        Random random = new Random(7);
        double[] radii = {1.0, 20.0, 100.0, 1_000.0, 1_000.0, 500_000.0};
        int checked = 0;
        for (int i = 0; i < 100_000; i++) {
            double latitude = switch (random.nextInt(4)) {
                case 0 -> random.nextDouble() * 180.0 - 90.0;
                case 1 -> 80.0 + random.nextDouble() * 10.0;
                case 2 -> -90.0 + random.nextDouble() * 10.0;
                default -> random.nextDouble() * 2.0 - 1.0;
            };
            double longitude = random.nextBoolean()
                    ? random.nextDouble() * 360.0 - 180.0
                    : Math.max(-180.0, Math.min(180.0,
                            (random.nextBoolean() ? 180.0 : -180.0) + (random.nextDouble() - 0.5) * 0.02));
            double radius = radii[random.nextInt(radii.length)];
            GeoBounds bounds = GeoBounds.around(latitude, longitude, radius);

            double angle = random.nextDouble() * 2.0 * Math.PI;
            double distance = radius / 6_371_000.0 * (0.9 + 0.1 * random.nextDouble());
            double phi1 = Math.toRadians(latitude);
            double lambda1 = Math.toRadians(longitude);
            double phi2 = Math.asin(Math.sin(phi1) * Math.cos(distance)
                    + Math.cos(phi1) * Math.sin(distance) * Math.cos(angle));
            double lambda2 = lambda1 + Math.atan2(
                    Math.sin(angle) * Math.sin(distance) * Math.cos(phi1),
                    Math.cos(distance) - Math.sin(phi1) * Math.sin(phi2));
            double latitude2 = Math.toDegrees(phi2);
            double longitude2 = ((Math.toDegrees(lambda2) + 540.0) % 360.0) - 180.0;

            if (GeoMath.distanceMeters(latitude, longitude, latitude2, longitude2) <= radius) {
                checked++;
                assertTrue(bounds.contains(latitude2, longitude2),
                        "missed " + latitude2 + "," + longitude2 + " for " + latitude + "," + longitude
                                + " r=" + radius + " box=" + bounds);
            }
        }
        assertTrue(checked > 50_000, "the generator must produce mostly in-radius points");
    }
}
