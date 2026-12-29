import 'dart:convert';
import 'package:crypto/crypto.dart';

/// Explicit camera intrinsics and lens-distortion calibration contracts.
////
//// Intrinsics map camera-frame points to pixels for one exact image pipeline.
//// This contract does not estimate calibration parameters or establish physical
//// accuracy; callers must supply independently measured calibration evidence.
enum ARCameraDistortionModel { none, brownConrady }

/// Crop/scale provenance for the image on which intrinsics are defined.
///
/// Coordinates are in the original sensor image. The output dimensions describe
/// the exact processed image delivered to the projection consumer.
class ARCameraImageGeometry {
  ARCameraImageGeometry({
    required this.sensorWidth,
    required this.sensorHeight,
    required this.cropLeft,
    required this.cropTop,
    required this.cropWidth,
    required this.cropHeight,
    required this.outputWidth,
    required this.outputHeight,
    required this.pipelineId,
  }) {
    if ([sensorWidth, sensorHeight, cropWidth, cropHeight, outputWidth, outputHeight]
        .any((v) => v <= 0) ||
        cropLeft < 0 || cropTop < 0 ||
        cropLeft + cropWidth > sensorWidth ||
        cropTop + cropHeight > sensorHeight ||
        pipelineId.trim().isEmpty || pipelineId.contains('|')) {
      throw ArgumentError('Camera image geometry must be positive and within sensor bounds.');
    }
  }

  final int sensorWidth;
  final int sensorHeight;
  final int cropLeft;
  final int cropTop;
  final int cropWidth;
  final int cropHeight;
  final int outputWidth;
  final int outputHeight;
  final String pipelineId;

  String get fingerprint {
    final canonical = [
      'JZ-CAMERA-IMAGE-GEOMETRY-V1', sensorWidth, sensorHeight, cropLeft,
      cropTop, cropWidth, cropHeight, outputWidth, outputHeight, pipelineId,
    ].join('|');
    return sha256.convert(utf8.encode(canonical)).toString();
  }

  double get scaleX => outputWidth / cropWidth;
  double get scaleY => outputHeight / cropHeight;

  bool matches(ARCameraImageGeometry other) =>
      sensorWidth == other.sensorWidth &&
      sensorHeight == other.sensorHeight &&
      cropLeft == other.cropLeft &&
      cropTop == other.cropTop &&
      cropWidth == other.cropWidth &&
      cropHeight == other.cropHeight &&
      outputWidth == other.outputWidth &&
      outputHeight == other.outputHeight &&
      pipelineId == other.pipelineId;
}

/// Brown–Conrady radial (k1,k2,k3) and tangential (p1,p2) coefficients.
class ARCameraLensDistortion {
  const ARCameraLensDistortion({
    this.model = ARCameraDistortionModel.none,
    this.k1 = 0,
    this.k2 = 0,
    this.k3 = 0,
    this.p1 = 0,
    this.p2 = 0,
  });

  final ARCameraDistortionModel model;
  final double k1;
  final double k2;
  final double k3;
  final double p1;
  final double p2;

  bool get hasFiniteCoefficients =>
      [k1, k2, k3, p1, p2].every((v) => v.isFinite);

  bool get isZero =>
      k1 == 0 && k2 == 0 && k3 == 0 && p1 == 0 && p2 == 0;
}

/// Pinhole intrinsics in pixels for one exact processed image size.
class ARCameraIntrinsics {
  ARCameraIntrinsics({
    required this.fx,
    required this.fy,
    required this.cx,
    required this.cy,
    required this.imageWidth,
    required this.imageHeight,
    this.distortion = const ARCameraLensDistortion(),
  }) {
    if (![fx, fy, cx, cy].every((v) => v.isFinite) ||
        fx <= 0 || fy <= 0 ||
        imageWidth <= 0 || imageHeight <= 0 ||
        cx < 0 || cx >= imageWidth || cy < 0 || cy >= imageHeight ||
        !distortion.hasFiniteCoefficients ||
        (distortion.model == ARCameraDistortionModel.none && !distortion.isZero)) {
      throw ArgumentError('Camera intrinsics or distortion coefficients are invalid.');
    }
  }

  final double fx;
  final double fy;
  final double cx;
  final double cy;
  final int imageWidth;
  final int imageHeight;
  final ARCameraLensDistortion distortion;

  /// Projects a camera-frame point (metres) into processed-image pixel space.
  ///
  /// Camera convention: +X right, +Y down, +Z forward. Points at/behind the
  /// camera plane and non-finite inputs are rejected. No clipping is applied.
  ARCameraPixel? project(double x, double y, double z) {
    if (![x, y, z].every((v) => v.isFinite) || z <= 0) return null;
    final nx = x / z;
    final ny = y / z;
    final d = distortion;
    var dx = nx;
    var dy = ny;
    if (d.model == ARCameraDistortionModel.brownConrady) {
      final r2 = nx * nx + ny * ny;
      final radial = 1 + d.k1 * r2 + d.k2 * r2 * r2 + d.k3 * r2 * r2 * r2;
      dx = nx * radial + 2 * d.p1 * nx * ny + d.p2 * (r2 + 2 * nx * nx);
      dy = ny * radial + d.p1 * (r2 + 2 * ny * ny) + 2 * d.p2 * nx * ny;
    }
    final px = fx * dx + cx;
    final py = fy * dy + cy;
    if (![px, py].every((v) => v.isFinite)) return null;
    return ARCameraPixel(px, py);
  }
}

class ARCameraPixel {
  const ARCameraPixel(this.x, this.y);
  final double x;
  final double y;
}

/// Device/camera-specific intrinsics profile with strict image-pipeline binding.
class ARVerifiedCameraIntrinsics {
  ARVerifiedCameraIntrinsics({
    required this.platformId,
    required this.deviceModelId,
    required this.cameraId,
    required this.cameraFrameId,
    required this.lensId,
    required this.calibrationMethod,
    required this.evidenceReference,
    required this.calibratedAt,
    required this.validUntil,
    required this.imageGeometry,
    required this.intrinsics,
    required this.rmsReprojectionErrorPixels,
    required this.maxReprojectionErrorPixels,
    this.calibrationToolVersion,
  }) {
    if ([platformId, deviceModelId, cameraId, cameraFrameId, lensId, calibrationMethod, evidenceReference]
            .any((v) => v.trim().isEmpty) ||
        (calibrationToolVersion != null && calibrationToolVersion!.trim().isEmpty)) {
      throw ArgumentError('Camera intrinsics identity and evidence are required.');
    }
    if (!validUntil.isAfter(calibratedAt) ||
        !rmsReprojectionErrorPixels.isFinite ||
        !maxReprojectionErrorPixels.isFinite ||
        rmsReprojectionErrorPixels < 0 ||
        maxReprojectionErrorPixels < rmsReprojectionErrorPixels ||
        intrinsics.imageWidth != imageGeometry.outputWidth ||
        intrinsics.imageHeight != imageGeometry.outputHeight) {
      throw ArgumentError('Camera intrinsics validity, error evidence or image dimensions are invalid.');
    }
  }

  final String platformId;
  final String deviceModelId;
  final String cameraId;
  /// Coordinate frame in which the calibrated camera intrinsics are defined.
  final String cameraFrameId;
  final String lensId;
  final String calibrationMethod;
  final String evidenceReference;
  final String? calibrationToolVersion;
  final DateTime calibratedAt;
  final DateTime validUntil;
  final ARCameraImageGeometry imageGeometry;
  final ARCameraIntrinsics intrinsics;

  /// Evidence supplied by the calibration producer, expressed in pixels.
  final double rmsReprojectionErrorPixels;
  final double maxReprojectionErrorPixels;

  /// Returns intrinsics only for exact identity, image geometry and error gates.
  ///
  /// maxCalibrationAge is measured against [now]. Reprojection thresholds are
  /// caller policy; this class does not independently validate the evidence.
  ARCameraIntrinsics? resolve({
    required String platformId,
    required String deviceModelId,
    required String cameraId,
    required String cameraFrameId,
    required String lensId,
    required ARCameraImageGeometry imageGeometry,
    required DateTime now,
    required Duration maxCalibrationAge,
    required double maxRmsReprojectionErrorPixels,
    required double maxMaxReprojectionErrorPixels,
  }) {
    if (maxCalibrationAge.isNegative ||
        !maxRmsReprojectionErrorPixels.isFinite ||
        !maxMaxReprojectionErrorPixels.isFinite ||
        maxRmsReprojectionErrorPixels < 0 ||
        maxMaxReprojectionErrorPixels < 0 ||
        this.platformId != platformId ||
        this.deviceModelId != deviceModelId ||
        this.cameraId != cameraId ||
        this.cameraFrameId != cameraFrameId ||
        this.lensId != lensId ||
        !this.imageGeometry.matches(imageGeometry) ||
        now.isBefore(calibratedAt) ||
        !now.isBefore(validUntil) ||
        now.difference(calibratedAt) > maxCalibrationAge ||
        rmsReprojectionErrorPixels > maxRmsReprojectionErrorPixels ||
        maxReprojectionErrorPixels > maxMaxReprojectionErrorPixels) {
      return null;
    }
    return intrinsics;
  }
}
