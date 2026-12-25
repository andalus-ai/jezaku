import 'dart:math' as math;

/// How far the height of a placement can be trusted.
enum ARVerticalPlacementQuality {
  /// The combined height error is small enough to use the measured difference.
  trusted,

  /// The height difference is a rough guess; show it, but say so.
  rough,

  /// The height difference is mostly noise, or the height is not known.
  unreliable,
}

/// The vertical offset to use between a viewer and a placed object, with the
/// evidence behind it.
class ARVerticalPlacement {
  const ARVerticalPlacement({
    required this.rawOffsetMeters,
    required this.offsetMeters,
    required this.uncertaintyMeters,
    required this.quality,
    required this.heightKnown,
    required this.accuracyKnown,
  });

  /// Object height minus viewer height as measured, in metres. Zero when a
  /// height is not known ([heightKnown] is false).
  final double rawOffsetMeters;

  /// The offset to place the object at: [rawOffsetMeters] with the part that
  /// is within the combined height error removed. Never larger than the raw
  /// offset and never of the opposite sign.
  final double offsetMeters;

  /// Combined 1-sigma height error of the two heights, in metres. Where an
  /// accuracy was not reported, the policy's assumed value is used.
  final double uncertaintyMeters;

  final ARVerticalPlacementQuality quality;

  /// False when either height is missing, so no offset could be measured.
  final bool heightKnown;

  /// True when both heights came with a reported accuracy.
  final bool accuracyKnown;

  /// The altitude to give the object so that it sits [offsetMeters] from a
  /// viewer at [viewerAltitudeMeters].
  double effectiveAltitudeMeters(double viewerAltitudeMeters) =>
      viewerAltitudeMeters + offsetMeters;

  Map<String, Object?> toMap() => <String, Object?>{
        'rawOffsetMeters': rawOffsetMeters,
        'offsetMeters': offsetMeters,
        'uncertaintyMeters': uncertaintyMeters,
        'quality': quality.name,
        'heightKnown': heightKnown,
        'accuracyKnown': accuracyKnown,
      };
}

/// Decides how much of a GPS height difference to believe.
///
/// GPS height is commonly several times worse than the horizontal fix, and two
/// heights taken on different days or by different phones differ by their
/// combined error even when the object is at the viewer's level. Using the raw
/// difference makes frames float or sink by metres. This policy removes the part
/// of the difference that is within [deadZoneSigmas] times the combined error
/// and keeps the rest, so a frame on the floor above (a difference well beyond
/// the error) is still above, and a frame at the same level is at the viewer's
/// level.
///
/// Heights are compared as given; the policy does not convert datums. Both
/// heights are expected to come from the same kind of fix on the same platform.
class ARVerticalPlacementPolicy {
  const ARVerticalPlacementPolicy({
    this.unknownAccuracyMeters = 10,
    this.minimumAccuracyMeters = 0.5,
    this.deadZoneSigmas = 1,
    this.trustedUncertaintyMeters = 3,
    this.roughUncertaintyMeters = 10,
  })  : assert(unknownAccuracyMeters > 0),
        assert(minimumAccuracyMeters > 0),
        assert(deadZoneSigmas >= 0),
        assert(trustedUncertaintyMeters > 0),
        assert(roughUncertaintyMeters >= trustedUncertaintyMeters);

  /// The height accuracy assumed for a side that did not report one, in metres.
  /// A typical phone GPS height is about this good outdoors.
  final double unknownAccuracyMeters;

  /// No GPS height is better than this; smaller reported values are raised to it.
  final double minimumAccuracyMeters;

  /// How many combined-error units of difference are treated as noise. Zero
  /// keeps the raw difference.
  final double deadZoneSigmas;

  /// Combined error up to this is [ARVerticalPlacementQuality.trusted].
  final double trustedUncertaintyMeters;

  /// Combined error up to this is [ARVerticalPlacementQuality.rough]; above it
  /// the placement is [ARVerticalPlacementQuality.unreliable].
  final double roughUncertaintyMeters;

  /// Resolves the vertical offset of an object at [anchorAltitudeMeters] seen
  /// by a viewer at [viewerAltitudeMeters].
  ///
  /// An accuracy that is missing, not finite or not positive counts as not
  /// reported. A height that is not finite, or exactly 0.0 with no reported
  /// accuracy (what platforms report when they have no height at all), counts
  /// as not known: the object is then placed at the viewer's level and the
  /// result is [ARVerticalPlacementQuality.unreliable].
  ARVerticalPlacement resolve({
    required double anchorAltitudeMeters,
    double? anchorAccuracyMeters,
    required double viewerAltitudeMeters,
    double? viewerAccuracyMeters,
  }) {
    final anchorAccuracy = _reported(anchorAccuracyMeters);
    final viewerAccuracy = _reported(viewerAccuracyMeters);
    final sigma = math.sqrt(
      _square(_assumed(anchorAccuracy)) + _square(_assumed(viewerAccuracy)),
    );
    final accuracyKnown = anchorAccuracy != null && viewerAccuracy != null;
    final heightKnown = _heightKnown(anchorAltitudeMeters, anchorAccuracy) &&
        _heightKnown(viewerAltitudeMeters, viewerAccuracy);
    if (!heightKnown) {
      return ARVerticalPlacement(
        rawOffsetMeters: 0,
        offsetMeters: 0,
        uncertaintyMeters: sigma,
        quality: ARVerticalPlacementQuality.unreliable,
        heightKnown: false,
        accuracyKnown: accuracyKnown,
      );
    }
    final raw = anchorAltitudeMeters - viewerAltitudeMeters;
    final magnitude = math.max(0.0, raw.abs() - deadZoneSigmas * sigma);
    return ARVerticalPlacement(
      rawOffsetMeters: raw,
      offsetMeters: raw < 0 ? -magnitude : magnitude,
      uncertaintyMeters: sigma,
      quality: sigma <= trustedUncertaintyMeters
          ? ARVerticalPlacementQuality.trusted
          : sigma <= roughUncertaintyMeters
              ? ARVerticalPlacementQuality.rough
              : ARVerticalPlacementQuality.unreliable,
      heightKnown: true,
      accuracyKnown: accuracyKnown,
    );
  }

  static double? _reported(double? accuracy) =>
      accuracy != null && accuracy.isFinite && accuracy > 0 ? accuracy : null;

  double _assumed(double? reported) =>
      math.max(minimumAccuracyMeters, reported ?? unknownAccuracyMeters);

  static bool _heightKnown(double altitude, double? reportedAccuracy) =>
      altitude.isFinite && !(altitude == 0 && reportedAccuracy == null);

  static double _square(double value) => value * value;
}
