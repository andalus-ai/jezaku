/// How wide an anchor reaches around the capture position.
enum CaptureAnchorPreset {
  tight,
  standard,
  area,
  perimeter,
}

/// Wording and numbers of each [CaptureAnchorPreset].
extension CaptureAnchorPresetDetails on CaptureAnchorPreset {
  String get label {
    return switch (this) {
      CaptureAnchorPreset.tight => 'Tight',
      CaptureAnchorPreset.standard => 'Standard',
      CaptureAnchorPreset.area => 'Area',
      CaptureAnchorPreset.perimeter => 'Perimeter',
    };
  }

  String get description {
    return switch (this) {
      CaptureAnchorPreset.tight => 'Best for a single object or table.',
      CaptureAnchorPreset.standard => 'Balanced for nearby memory sharing.',
      CaptureAnchorPreset.area => 'Covers a room, courtyard, or small venue.',
      CaptureAnchorPreset.perimeter => 'Scans the full 100 m nearby radius.',
    };
  }

  String get planLabel {
    return '$label - ${radiusMeters.round()} m';
  }

  double get radiusMeters {
    return switch (this) {
      CaptureAnchorPreset.tight => 15,
      CaptureAnchorPreset.standard => 30,
      CaptureAnchorPreset.area => 60,
      CaptureAnchorPreset.perimeter => 100,
    };
  }

  String get anchorType {
    return switch (this) {
      CaptureAnchorPreset.tight => 'Tight hybrid geo/orientation',
      CaptureAnchorPreset.standard => 'Hybrid geo/orientation',
      CaptureAnchorPreset.area => 'Area geo/orientation',
      CaptureAnchorPreset.perimeter => 'Perimeter geo/orientation',
    };
  }
}
