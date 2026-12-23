package tech.kayys.jezaku.spatial;

import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.spatial.AnchorConfidencePolicy.AnchorConfidence;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

class AnchorConfidencePolicyTest {
    @Test
    void scoresHighConfidenceHybridAnchor() {
        AnchorConfidence confidence = AnchorConfidencePolicy.evaluate(
                "hybrid",
                true,
                5.0,
                345.0,
                -12.5,
                1.25,
                3.2);

        assertEquals("high", confidence.level());
        assertEquals(100, confidence.score());
        assertTrue(confidence.reasons().contains("anchor_type_hybrid"));
        assertTrue(confidence.reasons().contains("gps_accuracy_high"));
        assertTrue(confidence.reasons().contains("orientation_heading_and_compass"));
        assertTrue(confidence.reasons().contains("altitude_present"));
        assertTrue(confidence.recommendedActions().isEmpty());
    }

    @Test
    void scoresMediumAnchorWhenGpsAndOrientationAreUsableButAltitudeIsMissing() {
        AnchorConfidence confidence = AnchorConfidencePolicy.evaluate(
                "geo",
                false,
                null,
                91.0,
                null,
                null,
                8.0);

        assertEquals("medium", confidence.level());
        assertTrue(confidence.score() >= 60);
        assertTrue(confidence.score() < 80);
        assertTrue(confidence.reasons().contains("gps_accuracy_medium"));
        assertTrue(confidence.reasons().contains("orientation_partial"));
        assertTrue(confidence.recommendedActions().contains("enable_altitude"));
        assertTrue(confidence.recommendedActions().contains("stabilize_camera_pose"));
    }

    @Test
    void capsLowAnchorWhenGpsAccuracyIsTooWeakForArPlacement() {
        AnchorConfidence confidence = AnchorConfidencePolicy.evaluate(
                "visual",
                true,
                12.0,
                12.0,
                -4.0,
                1.0,
                25.0);

        assertEquals("low", confidence.level());
        assertTrue(confidence.score() < 60);
        assertTrue(confidence.reasons().contains("gps_accuracy_low"));
        assertTrue(confidence.recommendedActions().contains("recapture_with_better_gps"));
    }

    @Test
    void explainsMissingSensorData() {
        AnchorConfidence confidence = AnchorConfidencePolicy.evaluate(
                "geo",
                false,
                null,
                null,
                null,
                null,
                null);

        assertEquals("low", confidence.level());
        assertTrue(confidence.score() < 60);
        assertTrue(confidence.reasons().contains("gps_accuracy_missing"));
        assertTrue(confidence.reasons().contains("orientation_missing"));
        assertTrue(confidence.recommendedActions().contains("recapture_with_better_gps"));
        assertTrue(confidence.recommendedActions().contains("calibrate_compass"));
        assertTrue(confidence.recommendedActions().contains("enable_altitude"));
        assertTrue(confidence.recommendedActions().contains("stabilize_camera_pose"));
    }

    private static AnchorConfidence hybrid(Double altitudeAccuracy, Double headingSpread) {
        return AnchorConfidencePolicy.evaluate(
                "hybrid", true, 5.0, 345.0, -12.5, 1.25, 3.2, altitudeAccuracy, headingSpread);
    }

    @Test
    void unknownNewValuesLeaveTheResultExactlyAsBefore() {
        AnchorConfidence before = AnchorConfidencePolicy.evaluate(
                "hybrid", true, 5.0, 345.0, -12.5, 1.25, 3.2);
        AnchorConfidence after = hybrid(null, null);

        assertEquals(before, after);
        assertTrue(after.reasons().contains("altitude_present"));
    }

    @Test
    void goodAltitudeAccuracyAndSteadyCompassStayHigh() {
        AnchorConfidence confidence = hybrid(3.0, 2.0);

        assertEquals("high", confidence.level());
        assertEquals(100, confidence.score());
        assertTrue(confidence.reasons().contains("altitude_accuracy_good"));
        assertTrue(confidence.reasons().contains("orientation_heading_and_compass"));
        assertTrue(confidence.recommendedActions().isEmpty());
    }

    @Test
    void fairAltitudeAccuracyStillAllowsHigh() {
        AnchorConfidence confidence = hybrid(12.0, null);

        assertEquals("high", confidence.level());
        assertTrue(confidence.reasons().contains("altitude_accuracy_fair"));
    }

    @Test
    void aPoorAltitudeFixCannotBeHighButStaysArUsable() {
        AnchorConfidence confidence = hybrid(40.0, null);

        assertEquals("medium", confidence.level());
        assertTrue(confidence.reasons().contains("altitude_accuracy_poor"));
        assertTrue(confidence.recommendedActions().contains("recapture_for_better_altitude"));
        assertTrue(confidence.score() >= 60 && confidence.score() < 80);
    }

    @Test
    void anUnsteadyCompassLowersTheScoreAndAsksForCalibration() {
        AnchorConfidence steady = hybrid(3.0, 2.0);
        AnchorConfidence unsteady = hybrid(3.0, 15.0);

        assertEquals("high", unsteady.level());
        assertTrue(unsteady.reasons().contains("orientation_unsteady"));
        assertTrue(unsteady.recommendedActions().contains("calibrate_compass"));
        assertTrue(unsteady.score() <= steady.score());
    }

    @Test
    void anUnreliableCompassCannotBeHighButStaysMedium() {
        AnchorConfidence confidence = hybrid(3.0, 45.0);

        assertEquals("medium", confidence.level());
        assertTrue(confidence.reasons().contains("orientation_unreliable"));
        assertTrue(confidence.recommendedActions().contains("calibrate_compass"));
    }

    @Test
    void boundaryValuesAreInclusiveOfTheBetterBand() {
        assertTrue(hybrid(5.0, null).reasons().contains("altitude_accuracy_good"));
        assertTrue(hybrid(15.0, null).reasons().contains("altitude_accuracy_fair"));
        assertTrue(hybrid(15.1, null).reasons().contains("altitude_accuracy_poor"));
        assertTrue(hybrid(null, 8.0).reasons().contains("orientation_heading_and_compass"));
        assertTrue(hybrid(null, 8.1).reasons().contains("orientation_unsteady"));
        assertTrue(hybrid(null, 30.0).reasons().contains("orientation_unsteady"));
        assertTrue(hybrid(null, 30.1).reasons().contains("orientation_unreliable"));
    }

    @Test
    void nonFiniteOrNegativeValuesAreTreatedAsUnknown() {
        AnchorConfidence baseline = hybrid(null, null);

        assertEquals(baseline, hybrid(Double.NaN, Double.POSITIVE_INFINITY));
        assertEquals(baseline, hybrid(-1.0, -5.0));
    }

    @Test
    void theNewValuesAreIgnoredWhenThereIsNoAltitudeOrOrientation() {
        AnchorConfidence confidence = AnchorConfidencePolicy.evaluate(
                "geo", false, null, null, null, null, 4.0, 3.0, 50.0);

        assertTrue(confidence.reasons().contains("altitude_missing"));
        assertTrue(confidence.reasons().contains("orientation_missing"));
        assertTrue(!confidence.reasons().contains("altitude_accuracy_good"));
        assertTrue(!confidence.reasons().contains("orientation_unreliable"));
    }
}
