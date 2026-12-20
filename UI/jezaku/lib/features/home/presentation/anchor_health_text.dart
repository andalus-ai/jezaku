import 'package:jejaku/features/home/models/anchor_health.dart';
import 'package:jejaku/l10n/l10n.dart';

extension AnchorHealthText on AnchorHealth {
  /// The label in the language the app is showing.
  String label(AppLocalizations l10n) {
    return switch (this) {
      AnchorHealth.needsCalibration => l10n.anchorHealthNeedsCalibration,
      AnchorHealth.calibrated => l10n.anchorHealthCalibrated,
      AnchorHealth.highPrecision => l10n.anchorHealthHighPrecision,
      AnchorHealth.goodPrecision => l10n.anchorHealthGoodPrecision,
    };
  }
}
