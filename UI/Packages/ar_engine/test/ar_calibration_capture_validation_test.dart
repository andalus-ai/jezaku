import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final started = DateTime.utc(2026, 12, 1);
  final completed = DateTime.utc(2026, 12, 1, 0, 5);
  final calibrated = DateTime.utc(2026, 12, 1, 0, 4);
  final evaluated = DateTime.utc(2026, 12, 1, 0, 6);
  final geometry = ARCameraImageGeometry(
    sensorWidth: 1920, sensorHeight: 1080, cropLeft: 0, cropTop: 0,
    cropWidth: 1920, cropHeight: 1080, outputWidth: 1920, outputHeight: 1080,
    pipelineId: 'camera-yuv-1920x1080-v1',
  );
  ARCalibrationFrameEvidence frame(String id, {
    double coverage = 0.1, double sharpness = 100,
    double saturation = 0.001, int corners = 54,
  }) => ARCalibrationFrameEvidence(
    frameId: id, capturedAt: started.add(Duration(seconds: int.parse(id))),
    imageReference: 'capture://session/$id', sha256: 'a' * 64,
    imageWidth: 1920, imageHeight: 1080, expectedCornerCount: 54,
    detectedCornerCount: corners, targetCoverageFraction: coverage,
    sharpnessScore: sharpness, saturatedPixelFraction: saturation,
  );
  ARCalibrationCaptureSession session({
    ARCalibrationCaptureState state = ARCalibrationCaptureState.completed,
    List<ARCalibrationFrameEvidence>? frames,
  }) => ARCalibrationCaptureSession(
    sessionId: 'session-1', platformId: 'android', deviceModelId: 'device-model-1',
    cameraId: '0', cameraFrameId: 'camera-back', lensId: 'wide',
    imageGeometry: geometry, startedAt: started,
    completedAt: state == ARCalibrationCaptureState.collecting ? null : completed,
    capturePipelineVersion: 'capture-v1',
    frames: frames ?? List.generate(12, (i) => frame(i.toString())),
    state: state,
  );
  const capturePolicy = ARCalibrationCapturePolicy(
    minimumCornerCompleteness: 0.9, minimumTargetCoverageFraction: 0.02,
    minimumSharpnessScore: 20, maximumSaturatedPixelFraction: 0.02,
  );
  const validationPolicy = ARCalibrationValidationPolicy(
    minimumAcceptedFrames: 10, maximumRmsReprojectionErrorPixels: 0.8,
    maximumPerPointReprojectionErrorPixels: 2,
  );
  List<ARCalibrationFrameResidual> residuals(Iterable<ARCalibrationFrameEvidence> frames) =>
      frames.map((f) => ARCalibrationFrameResidual(
        frameId: f.frameId, sampleCount: 54,
        rmsErrorPixels: 0.4, maximumErrorPixels: 0.9,
      )).toList();
  ARCalibrationValidationReport evaluate({
    ARCalibrationCaptureSession? capture,
    List<ARCalibrationFrameResidual>? errors,
    DateTime? calibrationTime,
  }) {
    final s = capture ?? session();
    return ARCalibrationValidationReport.evaluate(
      session: s, capturePolicy: capturePolicy, validationPolicy: validationPolicy,
      residuals: errors ?? residuals(s.frames),
      profileEvidenceDigest: 'b' * 64,
      calibratedAt: calibrationTime ?? calibrated, evaluatedAt: evaluated,
    );
  }

  test('accepts quality-gated completed session and residual evidence', () {
    final report = evaluate();
    expect(report.isAccepted, isTrue);
    expect(report.reason, 'validatedPendingHumanReview');
    expect(report.acceptedFrameCount, 12);
    expect(report.rmsReprojectionErrorPixels, closeTo(0.4, 1e-12));
    expect(report.maximumReprojectionErrorPixels, 0.9);
  });
  test('capture quality gates reject incomplete, blurry, small or saturated frames', () {
    final poor = [
      frame('1', corners: 20), frame('2', coverage: 0.001),
      frame('3', sharpness: 1), frame('4', saturation: 0.5),
      ...List.generate(8, (i) => frame((i + 5).toString())),
    ];
    final report = evaluate(capture: session(frames: poor));
    expect(report.isAccepted, isFalse);
    expect(report.reason, 'insufficientAcceptedFrames');
    expect(report.acceptedFrameCount, 8);
    expect(report.rejectedFrameCount, 4);
  });
  test('requires completed session and one residual summary per accepted frame', () {
    expect(evaluate(capture: session(state: ARCalibrationCaptureState.collecting)).reason,
        'sessionNotCompleted');
    final s = session();
    expect(evaluate(capture: s, errors: residuals(s.frames).take(11).toList()).reason,
        'residualEvidenceIncomplete');
    expect(evaluate(capture: s, errors: [...residuals(s.frames), residuals(s.frames).first])
        .reason, 'invalidResidualEvidence');
  });
  test('rejects future calibration time and excessive reprojection errors', () {
    expect(evaluate(calibrationTime: completed.add(const Duration(seconds: 1))).reason,
        'calibrationTimeInvalid');
    final s = session();
    final bad = residuals(s.frames).map((r) => ARCalibrationFrameResidual(
      frameId: r.frameId, sampleCount: r.sampleCount,
      rmsErrorPixels: 1.5, maximumErrorPixels: 3,
    )).toList();
    final report = evaluate(capture: s, errors: bad);
    expect(report.isAccepted, isFalse);
    expect(report.reason, 'reprojectionErrorExceeded');
  });
  test('profile cannot publish until human approval follows validation', () {
    final report = evaluate();
    final pending = ARCalibrationProfileReview(
      profileEvidenceDigest: 'b' * 64, validationSessionId: 'session-1',
      decision: ARCalibrationReviewDecision.pending,
    );
    expect(pending.canPublish(report), isFalse);
    final approved = ARCalibrationProfileReview(
      profileEvidenceDigest: 'b' * 64, validationSessionId: 'session-1',
      decision: ARCalibrationReviewDecision.approved, reviewerId: 'reviewer-7',
      reviewedAt: evaluated.add(const Duration(seconds: 1)),
    );
    expect(approved.canPublish(report), isTrue);
    final wrongDigest = ARCalibrationProfileReview(
      profileEvidenceDigest: 'c' * 64, validationSessionId: 'session-1',
      decision: ARCalibrationReviewDecision.approved, reviewerId: 'reviewer-7',
      reviewedAt: evaluated.add(const Duration(seconds: 1)),
    );
    expect(wrongDigest.canPublish(report), isFalse);
    final rejected = ARCalibrationProfileReview(
      profileEvidenceDigest: 'b' * 64, validationSessionId: 'session-1',
      decision: ARCalibrationReviewDecision.rejected, reviewerId: 'reviewer-7',
      reviewedAt: evaluated.add(const Duration(seconds: 1)),
    );
    expect(rejected.canPublish(report), isFalse);
  });
  test('rejects malformed frame and invalid review evidence', () {
    expect(() => ARCalibrationFrameEvidence(
      frameId: 'bad', capturedAt: started, imageReference: 'capture://bad',
      sha256: 'not-a-digest', imageWidth: 1920, imageHeight: 1080,
      expectedCornerCount: 54, detectedCornerCount: 54,
      targetCoverageFraction: 0.1, sharpnessScore: 10, saturatedPixelFraction: 0,
    ), throwsArgumentError);
    expect(() => ARCalibrationProfileReview(
      profileEvidenceDigest: 'bad', validationSessionId: 'session-1',
      decision: ARCalibrationReviewDecision.pending,
    ), throwsArgumentError);
  });
}
