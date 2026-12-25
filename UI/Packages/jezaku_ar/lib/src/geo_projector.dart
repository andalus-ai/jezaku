import 'package:ar_engine/ar_engine.dart';

import 'geo_anchor.dart';

class JejakuGeoProjector {
  const JejakuGeoProjector({
    this.earthRadiusMeters = 6378137,
    this.verticalPolicy,
  });

  final double earthRadiusMeters;

  /// When set, the height difference between viewer and anchor is not taken
  /// raw: the part within the combined GPS height error is removed (see
  /// [ARVerticalPlacementPolicy]). Null keeps the raw difference.
  final ARVerticalPlacementPolicy? verticalPolicy;

  /// The vertical placement of [anchor] as seen from [origin], or null when no
  /// [verticalPolicy] is set.
  ARVerticalPlacement? verticalPlacement({
    required JejakuGeoOrigin origin,
    required JejakuGeoAnchor anchor,
  }) {
    return verticalPolicy?.resolve(
      anchorAltitudeMeters: anchor.altitudeMeters,
      anchorAccuracyMeters: anchor.altitudeAccuracyMeters,
      viewerAltitudeMeters: origin.altitudeMeters,
      viewerAccuracyMeters: origin.altitudeAccuracyMeters,
    );
  }

  /// [anchor] with its altitude replaced by the one the [verticalPolicy]
  /// resolves for a viewer at [origin]; the anchor itself when there is no
  /// policy or the viewer's altitude is not finite. Position, heading and
  /// manual corrections are untouched.
  JejakuGeoAnchor anchorForViewer({
    required JejakuGeoOrigin origin,
    required JejakuGeoAnchor anchor,
  }) {
    final placement = verticalPlacement(origin: origin, anchor: anchor);
    if (placement == null || !origin.altitudeMeters.isFinite) {
      return anchor;
    }
    return anchor.copyWith(
      altitudeMeters: placement.effectiveAltitudeMeters(origin.altitudeMeters),
    );
  }

  ARVector3 toLocalPosition({
    required JejakuGeoOrigin origin,
    required JejakuGeoAnchor anchor,
  }) {
    return ARGeospatialProjector(
      earthRadiusMeters: earthRadiusMeters,
    ).toLocalPosition(
      origin: origin.toARGeoOrigin(),
      anchor: anchorForViewer(origin: origin, anchor: anchor)
          .toARGeospatialAnchor(),
    );
  }

  ARQuaternion toLocalRotation(JejakuGeoAnchor anchor) {
    return ARGeospatialProjector(
      earthRadiusMeters: earthRadiusMeters,
    ).toLocalRotation(anchor.toARGeospatialAnchor());
  }

  ARPoseInput toPoseInput({
    required JejakuGeoOrigin origin,
    required JejakuGeoAnchor anchor,
  }) {
    final pose = ARGeospatialProjector(
      earthRadiusMeters: earthRadiusMeters,
    ).toLocalPose(
      origin: origin.toARGeoOrigin(),
      anchor: anchorForViewer(origin: origin, anchor: anchor)
          .toARGeospatialAnchor(),
    );

    return ARPoseInput(
      x: pose.position.x,
      y: pose.position.y,
      z: pose.position.z,
      qx: pose.rotation.x,
      qy: pose.rotation.y,
      qz: pose.rotation.z,
      qw: pose.rotation.w,
    );
  }

  double distanceMeters({
    required JejakuGeoOrigin origin,
    required JejakuGeoAnchor anchor,
  }) {
    return ARGeospatialProjector(
      earthRadiusMeters: earthRadiusMeters,
    ).distanceMeters(
      origin: origin.toARGeoOrigin(),
      anchor: anchorForViewer(origin: origin, anchor: anchor)
          .toARGeospatialAnchor(),
    );
  }
}
