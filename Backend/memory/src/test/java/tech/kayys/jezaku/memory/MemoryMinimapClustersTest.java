package tech.kayys.jezaku.memory;

import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.geo.GeoMath;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryAnchor;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryMinimapCluster;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryMinimapDot;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryMinimapSummary;

import java.time.Instant;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

class MemoryMinimapClustersTest {
    private static final double RADIUS = 200.0;

    @Test
    void sectorsSplitTheRelativeBearingIntoEightClampedBuckets() {
        assertEquals(0, sector(0.0));
        assertEquals(0, sector(44.9));
        assertEquals(1, sector(45.0));
        assertEquals(4, sector(180.0));
        assertEquals(7, sector(359.9));
        assertEquals(7, sector(360.0));
        assertEquals(0, sector(-10.0));
    }

    @Test
    void emptyDotsHaveNoClustersAndAnEmptySummary() {
        assertEquals(List.of(), MemoryMinimapClusters.minimapClusters(List.of(), RADIUS));

        MemoryMinimapSummary summary = MemoryMinimapClusters.minimapSummary(List.of(), List.of());
        assertEquals(0, summary.dotCount());
        assertEquals(0, summary.clusterCount());
        assertEquals(0, summary.perimeterCount());
        assertEquals(0, summary.arReadyCount());
        assertNull(summary.nearestDistanceMeters());
        assertNull(summary.farthestDistanceMeters());
    }

    @Test
    void dotsAreGroupedBySectorInAscendingSectorOrder() {
        List<MemoryMinimapDot> dots = List.of(
                dot("far-east", 100.0, 100.0, 100.0 / RADIUS, false, false),
                dot("north-near", 10.0, 10.0, 10.0 / RADIUS, false, true),
                dot("north-far", 30.0, 30.0, 30.0 / RADIUS, false, false));

        List<MemoryMinimapCluster> clusters = MemoryMinimapClusters.minimapClusters(dots, RADIUS);

        assertEquals(2, clusters.size());
        assertEquals(0, clusters.get(0).sectorIndex());
        assertEquals(2, clusters.get(1).sectorIndex());
    }

    @Test
    void clusterReportsBoundsCountsDistancesAndTheNearestRepresentative() {
        List<MemoryMinimapDot> dots = List.of(
                dot("b", 20.0, 50.0, 0.25, false, false),
                dot("a", 10.0, 50.0, 0.05, false, true),
                dot("c", 40.0, 50.0, 0.20, false, true));

        MemoryMinimapCluster cluster = MemoryMinimapClusters.minimapClusters(dots, RADIUS).get(0);

        assertEquals(1, cluster.sectorIndex());
        assertEquals(45.0, cluster.startRelativeBearingDegrees());
        assertEquals(90.0, cluster.endRelativeBearingDegrees());
        assertEquals(67.5, cluster.centerRelativeBearingDegrees());
        assertEquals(3, cluster.count());
        assertEquals(0, cluster.perimeterCount());
        assertEquals(2, cluster.arReadyCount());
        assertEquals(10.0, cluster.nearestDistanceMeters());
        assertEquals(40.0, cluster.farthestDistanceMeters());
        assertEquals("a", cluster.representativeMemoryId());
        assertEquals("media-a", cluster.representativeMediaId());
        assertEquals("thumb-a", cluster.representativeThumbnailUrl());

        double averageRatio = (0.25 + 0.05 + 0.20) / 3.0;
        var expected = GeoMath.relativeOffset(averageRatio * RADIUS, 67.5, RADIUS);
        assertEquals(expected.x(), cluster.relativeX());
        assertEquals(expected.y(), cluster.relativeY());
    }

    @Test
    void aPerimeterDotPinsTheClusterToTheRadius() {
        List<MemoryMinimapDot> dots = List.of(
                dot("inner", 20.0, 100.0, 0.10, false, false),
                dot("rim", 190.0, 100.0, 0.95, true, false));

        MemoryMinimapCluster cluster = MemoryMinimapClusters.minimapClusters(dots, RADIUS).get(0);

        assertEquals(1, cluster.perimeterCount());
        var expected = GeoMath.relativeOffset(RADIUS, cluster.centerRelativeBearingDegrees(), RADIUS);
        assertEquals(expected.x(), cluster.relativeX());
        assertEquals(expected.y(), cluster.relativeY());
    }

    @Test
    void summaryCountsPerimeterAndArReadyDotsAndTheDistanceRange() {
        List<MemoryMinimapDot> dots = List.of(
                dot("a", 10.0, 10.0, 0.05, false, true),
                dot("b", 190.0, 100.0, 0.95, true, false),
                dot("c", 60.0, 100.0, 0.30, false, true));
        List<MemoryMinimapCluster> clusters = MemoryMinimapClusters.minimapClusters(dots, RADIUS);

        MemoryMinimapSummary summary = MemoryMinimapClusters.minimapSummary(dots, clusters);

        assertEquals(3, summary.dotCount());
        assertEquals(clusters.size(), summary.clusterCount());
        assertEquals(1, summary.perimeterCount());
        assertEquals(2, summary.arReadyCount());
        assertEquals(10.0, summary.nearestDistanceMeters());
        assertEquals(190.0, summary.farthestDistanceMeters());
    }

    private static int sector(double relativeBearing) {
        return MemoryMinimapClusters.minimapClusterSector(
                dot("x", 10.0, relativeBearing, 0.05, false, false));
    }

    private static MemoryMinimapDot dot(
            String id,
            double distanceMeters,
            double relativeBearingDegrees,
            double distanceRatio,
            boolean perimeter,
            boolean arReady) {
        MemoryAnchor anchor = new MemoryAnchor(
                "gps", "good", arReady, 1, "capture", Instant.EPOCH, null,
                null, null, null, null, null, null);
        return new MemoryMinimapDot(
                id, "owner", "media-" + id, "ready", "approved", true, true,
                "https://media.test/" + id, "thumb-" + id, null, null, null, null,
                anchor, List.of(), null, distanceMeters, distanceRatio, perimeter,
                relativeBearingDegrees, relativeBearingDegrees, 0.0, 0.0, null,
                Instant.EPOCH, null);
    }
}
