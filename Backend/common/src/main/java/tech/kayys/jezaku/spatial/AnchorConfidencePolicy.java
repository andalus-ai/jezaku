package tech.kayys.jezaku.spatial;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;

/**
 * Explains how much a captured anchor can be trusted for AR placement.
 *
 * <p>The optional {@code altitudeAccuracyMeters} and {@code headingSpreadDegrees}
 * come from newer clients. When they are absent the result is exactly what it was
 * before they existed. When present they can only lower confidence: a frame whose
 * height is uncertain by tens of metres, or whose compass was swinging while it was
 * captured, is not reported as "high" just because those sensors returned a number.
 * They never push a frame below "medium" on their own, so {@code arReady}, which the
 * memory service derives from the level, is not changed by them; the reasons and
 * recommended actions tell the owner what to improve. Non-finite or negative values
 * are treated as unknown.
 */
public final class AnchorConfidencePolicy {
    /** Vertical accuracy at or below this is good enough to trust the height. */
    static final double GOOD_ALTITUDE_ACCURACY_METERS = 5.0;
    /** Above this the height is not trusted and cannot support a "high" level. */
    static final double POOR_ALTITUDE_ACCURACY_METERS = 15.0;
    /** Compass spread above this during capture means the heading was unsteady. */
    static final double UNSTEADY_HEADING_SPREAD_DEGREES = 8.0;
    /** Compass spread above this means the heading cannot be relied on at all. */
    static final double UNRELIABLE_HEADING_SPREAD_DEGREES = 30.0;

    private AnchorConfidencePolicy() {
    }

    public static AnchorConfidence evaluate(
            String anchorType,
            boolean hasAltitude,
            Double headingDegrees,
            Double compassDegrees,
            Double pitchDegrees,
            Double rollDegrees,
            Double gpsAccuracyMeters) {
        return evaluate(
                anchorType,
                hasAltitude,
                headingDegrees,
                compassDegrees,
                pitchDegrees,
                rollDegrees,
                gpsAccuracyMeters,
                null,
                null);
    }

    public static AnchorConfidence evaluate(
            String anchorType,
            boolean hasAltitude,
            Double headingDegrees,
            Double compassDegrees,
            Double pitchDegrees,
            Double rollDegrees,
            Double gpsAccuracyMeters,
            Double altitudeAccuracyMeters,
            Double headingSpreadDegrees) {
        Double altitudeAccuracy = knownNonNegative(altitudeAccuracyMeters);
        Double headingSpread = knownNonNegative(headingSpreadDegrees);
        boolean altitudeTrusted = hasAltitude
                && (altitudeAccuracy == null || altitudeAccuracy <= POOR_ALTITUDE_ACCURACY_METERS);
        boolean orientationTrusted = headingSpread == null
                || headingSpread <= UNRELIABLE_HEADING_SPREAD_DEGREES;
        String level = level(altitudeTrusted, orientationTrusted, headingDegrees, compassDegrees, gpsAccuracyMeters);
        List<String> reasons = new ArrayList<>();
        LinkedHashSet<String> recommendedActions = new LinkedHashSet<>();
        int score = anchorTypeScore(anchorType, reasons);

        score += gpsAccuracyScore(gpsAccuracyMeters, reasons, recommendedActions);
        score += orientationScore(headingDegrees, compassDegrees, headingSpread, reasons, recommendedActions);
        score += altitudeScore(hasAltitude, altitudeAccuracy, reasons, recommendedActions);
        score += poseScore(pitchDegrees, rollDegrees, reasons, recommendedActions);
        return new AnchorConfidence(
                scoreForLevel(level, score),
                level,
                List.copyOf(reasons),
                List.copyOf(recommendedActions));
    }

    private static Double knownNonNegative(Double value) {
        return value != null && Double.isFinite(value) && value >= 0.0 ? value : null;
    }

    private static String level(
            boolean hasAltitude,
            boolean orientationTrusted,
            Double headingDegrees,
            Double compassDegrees,
            Double gpsAccuracyMeters) {
        boolean hasOrientation = headingDegrees != null || compassDegrees != null;
        if (gpsAccuracyMeters != null
                && gpsAccuracyMeters <= 5.0
                && hasOrientation
                && orientationTrusted
                && hasAltitude) {
            return "high";
        }
        if (gpsAccuracyMeters != null && gpsAccuracyMeters <= 15.0 && hasOrientation) {
            return "medium";
        }
        return "low";
    }

    private static int anchorTypeScore(String anchorType, List<String> reasons) {
        if ("hybrid".equals(anchorType)) {
            reasons.add("anchor_type_hybrid");
            return 5;
        }
        if ("visual".equals(anchorType)) {
            reasons.add("anchor_type_visual");
            return 4;
        }
        reasons.add("anchor_type_geo");
        return 3;
    }

    private static int gpsAccuracyScore(
            Double accuracy,
            List<String> reasons,
            LinkedHashSet<String> recommendedActions) {
        if (accuracy == null) {
            reasons.add("gps_accuracy_missing");
            recommendedActions.add("recapture_with_better_gps");
            return 0;
        }
        if (accuracy <= 5.0) {
            reasons.add("gps_accuracy_high");
            return 45;
        }
        if (accuracy <= 15.0) {
            reasons.add("gps_accuracy_medium");
            return 35;
        }
        if (accuracy <= 50.0) {
            reasons.add("gps_accuracy_low");
            recommendedActions.add("recapture_with_better_gps");
            return 15;
        }
        reasons.add("gps_accuracy_poor");
        recommendedActions.add("recapture_with_better_gps");
        return 0;
    }

    private static int orientationScore(
            Double headingDegrees,
            Double compassDegrees,
            Double headingSpread,
            List<String> reasons,
            LinkedHashSet<String> recommendedActions) {
        boolean hasHeading = headingDegrees != null;
        boolean hasCompass = compassDegrees != null;
        if ((hasHeading || hasCompass) && headingSpread != null) {
            if (headingSpread > UNRELIABLE_HEADING_SPREAD_DEGREES) {
                reasons.add("orientation_unreliable");
                recommendedActions.add("calibrate_compass");
                return 4;
            }
            if (headingSpread > UNSTEADY_HEADING_SPREAD_DEGREES) {
                reasons.add("orientation_unsteady");
                recommendedActions.add("calibrate_compass");
                return hasHeading && hasCompass ? 12 : 10;
            }
        }
        if (hasHeading && hasCompass) {
            reasons.add("orientation_heading_and_compass");
            return 20;
        }
        if (hasHeading || hasCompass) {
            reasons.add("orientation_partial");
            return 16;
        }
        reasons.add("orientation_missing");
        recommendedActions.add("calibrate_compass");
        return 0;
    }

    private static int altitudeScore(
            boolean hasAltitude,
            Double altitudeAccuracy,
            List<String> reasons,
            LinkedHashSet<String> recommendedActions) {
        if (hasAltitude && altitudeAccuracy != null) {
            if (altitudeAccuracy <= GOOD_ALTITUDE_ACCURACY_METERS) {
                reasons.add("altitude_accuracy_good");
                return 20;
            }
            if (altitudeAccuracy <= POOR_ALTITUDE_ACCURACY_METERS) {
                reasons.add("altitude_accuracy_fair");
                return 12;
            }
            reasons.add("altitude_accuracy_poor");
            recommendedActions.add("recapture_for_better_altitude");
            return 4;
        }
        if (hasAltitude) {
            reasons.add("altitude_present");
            return 20;
        }
        reasons.add("altitude_missing");
        recommendedActions.add("enable_altitude");
        return 0;
    }

    private static int poseScore(
            Double pitchDegrees,
            Double rollDegrees,
            List<String> reasons,
            LinkedHashSet<String> recommendedActions) {
        boolean hasPitch = pitchDegrees != null;
        boolean hasRoll = rollDegrees != null;
        if (hasPitch && hasRoll) {
            reasons.add("pose_pitch_and_roll");
            return 10;
        }
        if (hasPitch || hasRoll) {
            reasons.add("pose_partial");
            recommendedActions.add("stabilize_camera_pose");
            return 5;
        }
        reasons.add("pose_missing");
        recommendedActions.add("stabilize_camera_pose");
        return 0;
    }

    private static int scoreForLevel(String level, int score) {
        if ("high".equals(level)) {
            return Math.min(100, Math.max(80, score));
        }
        if ("medium".equals(level)) {
            return Math.min(79, Math.max(60, score));
        }
        return Math.min(59, Math.max(0, score));
    }

    public record AnchorConfidence(
            int score,
            String level,
            List<String> reasons,
            List<String> recommendedActions) {
    }
}
