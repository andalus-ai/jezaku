import 'dart:math' as math;

import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/l10n/l10n.dart';

/// The line shown for a frame whose height can not be trusted, or null when
/// there is nothing to say (no policy, or a trusted height).
///
/// Most frames are not trusted today: a phone's GPS height is rarely better
/// than a few metres, so this is for the single frame the viewer is aiming at,
/// not for every frame in view.
String? arVerticalPlacementHint(
  AppLocalizations l10n,
  ARVerticalPlacement? placement,
) {
  if (placement == null) {
    return null;
  }
  if (!placement.heightKnown) {
    return l10n.arHeightUnknownHint;
  }
  if (placement.quality == ARVerticalPlacementQuality.trusted) {
    return null;
  }
  return l10n.arHeightApproximateHint(
    math.max(1, placement.uncertaintyMeters.round()),
  );
}
