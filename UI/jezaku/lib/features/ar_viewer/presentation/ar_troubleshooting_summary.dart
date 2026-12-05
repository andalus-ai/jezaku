import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';

/// The one-line "something needs attention" summary shown above the HUD when
/// the AR session, scene sync, cloud anchors or models have a problem.
///
/// Problems are ranked: a session health issue wins over runtime diagnostics,
/// then native scene failures, cloud anchors, model preflight and finally
/// plain device limitations (the only case that is not a fault).
class ARTroubleshootingSummary {
  const ARTroubleshootingSummary({
    required this.title,
    required this.message,
    required this.isDeviceLimitation,
  });

  /// `null` when there is nothing to report.
  static ARTroubleshootingSummary? evaluate(
    ARMemorySceneDiagnostics diagnostics,
  ) {
    final hasIssue = diagnostics.hasSessionHealthIssue ||
        diagnostics.hasRuntimeDiagnosticsIssue ||
        diagnostics.hasNativeSceneFailure ||
        diagnostics.hasCloudAnchorFailures ||
        diagnostics.hasModelPreflightIssues ||
        diagnostics.hasSessionConfigDowngrades;
    if (!hasIssue) {
      return null;
    }
    return ARTroubleshootingSummary(
      title: _title(diagnostics),
      message: _message(diagnostics),
      isDeviceLimitation: diagnostics.hasSessionConfigDowngrades &&
          !diagnostics.hasSessionHealthIssue &&
          !diagnostics.hasRuntimeDiagnosticsIssue &&
          !diagnostics.hasNativeSceneFailure &&
          !diagnostics.hasCloudAnchorFailures &&
          !diagnostics.hasModelPreflightIssues,
    );
  }

  final String title;
  final String message;

  /// True when the device simply lacks a feature, so nothing is broken.
  final bool isDeviceLimitation;

  String get actionLabel => isDeviceLimitation
      ? 'DEVICE LIMITATION · View details'
      : 'TROUBLESHOOT · View details';

  static String _title(ARMemorySceneDiagnostics diagnostics) {
    if (diagnostics.hasSessionHealthIssue) {
      return diagnostics.sessionHealthStatusLabel;
    }
    if (diagnostics.hasRuntimeDiagnosticsIssue) {
      return diagnostics.runtimeDiagnosticsStatusLabel;
    }
    if (diagnostics.hasNativeSceneFailure) {
      return 'Scene synchronization issue';
    }
    if (diagnostics.hasCloudAnchorFailures) {
      return 'Cloud anchor needs attention';
    }
    if (diagnostics.hasModelPreflightIssues) {
      return 'Some anchor models need attention';
    }
    return 'Device capability limitation';
  }

  static String _message(ARMemorySceneDiagnostics diagnostics) {
    return diagnostics.sessionHealthGuidance?.message ??
        diagnostics.runtimeDiagnosticsGuidanceLabel ??
        (diagnostics.hasNativeSceneFailure
            ? diagnostics.nativeSceneFailureMessage
            : null) ??
        (diagnostics.hasCloudAnchorFailures
            ? diagnostics.cloudAnchorStatusLabel
            : null) ??
        (diagnostics.hasModelPreflightIssues
            ? diagnostics.modelPreflightStatusLabel
            : null) ??
        (diagnostics.hasSessionConfigDowngrades
            ? 'This device cannot provide: '
                '${diagnostics.unsupportedSessionFeatureLabels.join(', ')}. '
                'AR viewing remains available with reduced capabilities.'
            : null) ??
        diagnostics.sessionHealthDetailLabel;
  }
}
