part of '../anchor_memory.dart';

class AnchorLocalPose {
  const AnchorLocalPose({
    required this.x,
    required this.y,
    required this.z,
    required this.qx,
    required this.qy,
    required this.qz,
    required this.qw,
    this.planeId,
    this.surfaceType = 'unknown',
    this.distanceMeters,
    this.confidence = 1,
    this.capturedAt,
  });

  final double x;
  final double y;
  final double z;
  final double qx;
  final double qy;
  final double qz;
  final double qw;
  final String? planeId;
  final String surfaceType;
  final double? distanceMeters;
  final double confidence;
  final DateTime? capturedAt;

  bool get isPlane {
    return surfaceType == 'plane' || surfaceType == 'planeAnchor';
  }

  String get surfaceTypeLabel {
    return switch (surfaceType) {
      'plane' || 'planeAnchor' => 'Tracked plane',
      'estimatedHorizontalPlane' => 'Estimated horizontal plane',
      'estimatedVerticalPlane' => 'Estimated vertical plane',
      'hangingPhotoFrame' => 'Hanging photo frame',
      'featurePoint' => 'Feature point',
      'unknown' => 'Unknown surface',
      _ => surfaceType,
    };
  }

  String get surfaceLabel {
    final distance = distanceMeters;
    final distanceLabel =
        distance == null ? null : '${distance.toStringAsFixed(2)} m';
    final kind = surfaceType == 'hangingPhotoFrame'
        ? 'Hanging frame anchor'
        : isPlane
            ? 'Wall/plane anchor'
            : 'Feature anchor';
    return distanceLabel == null ? kind : '$kind - $distanceLabel';
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'x': x,
      'y': y,
      'z': z,
      'qx': qx,
      'qy': qy,
      'qz': qz,
      'qw': qw,
      'planeId': planeId,
      'surfaceType': surfaceType,
      'distanceMeters': distanceMeters,
      'confidence': confidence,
      'capturedAt': capturedAt?.toIso8601String(),
    };
  }

  factory AnchorLocalPose.fromMap(Map<String, Object?> map) {
    return AnchorLocalPose(
      x: _doubleValue(map['x'], 0),
      y: _doubleValue(map['y'], 0),
      z: _doubleValue(map['z'], 0),
      qx: _doubleValue(map['qx'], 0),
      qy: _doubleValue(map['qy'], 0),
      qz: _doubleValue(map['qz'], 0),
      qw: _doubleValue(map['qw'], 1),
      planeId: map['planeId'] as String?,
      surfaceType: (map['surfaceType'] as String?) ?? 'unknown',
      distanceMeters: _nullableDoubleValue(map['distanceMeters']),
      confidence: _doubleValue(map['confidence'], 1),
      capturedAt: _dateTimeValue(map['capturedAt']),
    );
  }
}

class AnchorCalibrationSuggestion {
  const AnchorCalibrationSuggestion({
    required this.title,
    required this.description,
    required this.eastMeters,
    required this.northMeters,
    required this.upMeters,
  });

  final String title;
  final String description;
  final double eastMeters;
  final double northMeters;
  final double upMeters;

  String get offsetLabel {
    return 'East ${eastMeters.toStringAsFixed(1)} m, '
        'north ${northMeters.toStringAsFixed(1)} m, '
        'up ${upMeters.toStringAsFixed(1)} m';
  }
}
