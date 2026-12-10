package tech.kayys.jezaku.memory;

import tech.kayys.jezaku.memory.MemoryDtos.MemoryMinimapCluster;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryMinimapDot;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryMinimapSummary;

import java.util.Comparator;
import java.util.List;

import static tech.kayys.jezaku.geo.GeoMath.relativeOffset;
import static tech.kayys.jezaku.geo.GeoMath.round2;

/**
 * Pure minimap grouping rules: dots are bucketed into equal bearing sectors
 * around the viewer and summarised. Stateless so it can be unit-tested without
 * Quarkus; {@link MemoryService} supplies the visible dots.
 */
final class MemoryMinimapClusters {
    private static final int MINIMAP_CLUSTER_SECTOR_COUNT = 8;
    private static final double MINIMAP_CLUSTER_SECTOR_DEGREES = 360.0 / MINIMAP_CLUSTER_SECTOR_COUNT;

    private MemoryMinimapClusters() {
    }

    static MemoryMinimapSummary minimapSummary(
            List<MemoryMinimapDot> dots,
            List<MemoryMinimapCluster> clusters) {
        return new MemoryMinimapSummary(
                dots.size(),
                clusters.size(),
                (int) dots.stream().filter(MemoryMinimapDot::perimeter).count(),
                (int) dots.stream().filter(dot -> dot.anchor() != null && dot.anchor().arReady()).count(),
                dots.stream()
                        .map(MemoryMinimapDot::distanceMeters)
                        .min(Double::compareTo)
                        .orElse(null),
                dots.stream()
                        .map(MemoryMinimapDot::distanceMeters)
                        .max(Double::compareTo)
                        .orElse(null));
    }

    static List<MemoryMinimapCluster> minimapClusters(List<MemoryMinimapDot> dots, double radiusMeters) {
        return dots.stream()
                .collect(java.util.stream.Collectors.groupingBy(
                        MemoryMinimapClusters::minimapClusterSector,
                        java.util.TreeMap::new,
                        java.util.stream.Collectors.toList()))
                .entrySet()
                .stream()
                .map(entry -> minimapCluster(entry.getKey(), entry.getValue(), radiusMeters))
                .toList();
    }

    static int minimapClusterSector(MemoryMinimapDot dot) {
        int sector = (int) Math.floor(dot.relativeBearingDegrees() / MINIMAP_CLUSTER_SECTOR_DEGREES);
        return Math.min(MINIMAP_CLUSTER_SECTOR_COUNT - 1, Math.max(0, sector));
    }

    private static MemoryMinimapCluster minimapCluster(
            int sectorIndex,
            List<MemoryMinimapDot> dots,
            double radiusMeters) {
        MemoryMinimapDot representative = dots.stream()
                .min(Comparator.comparingDouble(MemoryMinimapDot::distanceMeters))
                .orElseThrow();
        double startBearing = sectorIndex * MINIMAP_CLUSTER_SECTOR_DEGREES;
        double endBearing = (sectorIndex + 1) * MINIMAP_CLUSTER_SECTOR_DEGREES;
        double centerBearing = startBearing + (MINIMAP_CLUSTER_SECTOR_DEGREES / 2.0);
        boolean hasPerimeterDot = dots.stream().anyMatch(MemoryMinimapDot::perimeter);
        double clusterDistance = (hasPerimeterDot
                ? 1.0
                : dots.stream()
                        .mapToDouble(MemoryMinimapDot::distanceRatio)
                        .average()
                        .orElse(0.0)) * radiusMeters;
        var offset = relativeOffset(clusterDistance, centerBearing, radiusMeters);
        return new MemoryMinimapCluster(
                sectorIndex,
                round2(startBearing),
                round2(endBearing),
                round2(centerBearing),
                dots.size(),
                (int) dots.stream().filter(MemoryMinimapDot::perimeter).count(),
                (int) dots.stream().filter(dot -> dot.anchor() != null && dot.anchor().arReady()).count(),
                dots.stream()
                        .map(MemoryMinimapDot::distanceMeters)
                        .min(Double::compareTo)
                        .orElse(0.0),
                dots.stream()
                        .map(MemoryMinimapDot::distanceMeters)
                        .max(Double::compareTo)
                        .orElse(0.0),
                offset.x(),
                offset.y(),
                representative.id(),
                representative.mediaId(),
                representative.thumbnailUrl());
    }
}
