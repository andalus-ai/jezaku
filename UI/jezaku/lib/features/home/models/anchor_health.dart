/// How trustworthy an anchor's placement is, as shown on memory chips.
enum AnchorHealth {
  needsCalibration('Needs calibration'),
  calibrated('Calibrated'),
  highPrecision('High precision'),
  goodPrecision('Good precision');

  const AnchorHealth(this.englishLabel);

  /// Stable English wording for diagnostics and exported text. Screens use
  /// the localized label from `anchor_health_text.dart`.
  final String englishLabel;
}
