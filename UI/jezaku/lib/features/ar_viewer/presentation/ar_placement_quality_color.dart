import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:material_ui/material_ui.dart';

/// Accent for a placement-quality grade on the dark AR HUD.
///
/// These are light tints because they sit on the HUD's translucent dark
/// surfaces in both app themes. Every grade is also written out as text
/// (`JejakuPlacementQuality.label`), so colour is never the only signal.
Color arPlacementQualityColor(JejakuPlacementQuality quality) {
  return switch (quality) {
    JejakuPlacementQuality.stable => Colors.greenAccent.shade100,
    JejakuPlacementQuality.usable => Colors.lightBlueAccent.shade100,
    JejakuPlacementQuality.needsCalibration => Colors.amberAccent.shade100,
    JejakuPlacementQuality.unreliable => Colors.redAccent.shade100,
  };
}
