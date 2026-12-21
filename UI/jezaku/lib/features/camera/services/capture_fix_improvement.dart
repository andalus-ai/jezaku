import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/services/capture_fix_refiner.dart';

/// What happened when the person asked for a better GPS fix for a capture
/// that is already staged.
enum FixImprovementOutcome {
  /// The staged capture now uses the better fix.
  improved,

  /// The new fix is no more accurate than the one already stored.
  notBetter,

  /// The new fix is too far from the capture to be the same place, so the
  /// person has probably walked away; the capture keeps its own coordinates.
  movedAway,

  /// The device gave no fix (location off, denied or too slow).
  unavailable,

  /// There is nothing to compare with: no staged capture.
  noReference,
}

/// The result of [decideFixImprovement]: the outcome, and the snapshot to
/// store when it is [FixImprovementOutcome.improved].
class FixImprovement {
  const FixImprovement(this.outcome, [this.snapshot]);

  final FixImprovementOutcome outcome;
  final CaptureSensorSnapshot? snapshot;
}

/// Decides whether a [fresh] fix should replace the coordinates of [staged].
///
/// A better fix only ever comes from measuring again. The reported accuracy is
/// never edited by hand or set to a made-up number. The fresh fix is used only
/// when it is more accurate than the stored one and consistent with it: the
/// two positions must be no further apart than their accuracies added together,
/// otherwise the person has moved and the capture must keep the place it was
/// taken. A capture that only has sample coordinates is always far from a real
/// fix, so it is never "improved" into one.
FixImprovement decideFixImprovement({
  required CaptureSensorSnapshot staged,
  required CaptureLocationFix? fresh,
}) {
  if (fresh == null) {
    return const FixImprovement(FixImprovementOutcome.unavailable);
  }
  if (!(fresh.gpsAccuracyMeters < staged.gpsAccuracyMeters)) {
    return const FixImprovement(FixImprovementOutcome.notBetter);
  }
  final distance = fixDistanceMeters(
    CaptureLocationFix(
      latitude: staged.latitude,
      longitude: staged.longitude,
      altitudeMeters: staged.altitudeMeters,
      gpsAccuracyMeters: staged.gpsAccuracyMeters,
    ),
    fresh,
  );
  if (distance > staged.gpsAccuracyMeters + fresh.gpsAccuracyMeters) {
    return const FixImprovement(FixImprovementOutcome.movedAway);
  }
  // The altitude and its accuracy travel together: take the new pair only when
  // the new fix says how good its altitude is.
  final hasAltitudeAccuracy = fresh.altitudeAccuracyMeters != null;
  return FixImprovement(
    FixImprovementOutcome.improved,
    staged.copyWith(
      latitude: fresh.latitude,
      longitude: fresh.longitude,
      gpsAccuracyMeters: fresh.gpsAccuracyMeters,
      altitudeMeters: hasAltitudeAccuracy ? fresh.altitudeMeters : null,
      altitudeAccuracyMeters: fresh.altitudeAccuracyMeters,
    ),
  );
}
