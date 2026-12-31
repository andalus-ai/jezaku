import 'dart:convert';
import 'dart:io';

import 'package:ar_engine/ar_engine.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('S25 publisher and reviewer golden signatures interoperate', () async {
    final fixture = jsonDecode(
      File('test/fixtures/calibration-s25-ed25519-interoperability-v1.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    final verifier = ARCryptographyEd25519Verifier();

    final payload = fixture['profilePayload'] as String;
    final digest = await Sha256().hash(utf8.encode(payload));
    expect(
      digest.bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join(),
      fixture['evidenceDigestSha256Hex'],
    );

    final publisherKey = ARCryptographyEd25519Verifier.decodeRawPublicKey(
      fixture['publisherPublicKeySpkiBase64'] as String,
    );
    final reviewerKey = ARCryptographyEd25519Verifier.decodeRawPublicKey(
      fixture['reviewerPublicKeySpkiBase64'] as String,
    );
    expect(publisherKey, hasLength(32));
    expect(reviewerKey, hasLength(32));

    expect(
      await verifier.verifyEd25519(
        publicKey: publisherKey!,
        message: digest.bytes,
        signature: base64.decode(fixture['publisherSignatureBase64'] as String),
      ),
      isTrue,
    );

    final timestamps = fixture['timestamps'] as Map<String, dynamic>;
    final expectedAttestation = [
      'JEZAKU-CALIBRATION-REVIEW-V1',
      'rear-wide-v1',
      '7',
      'android',
      'device-model-x',
      '0',
      'wide',
      'android.sensor-event.device',
      'android.camera.back.wide',
      'geom-sha256-v1',
      timestamps['calibratedAt'],
      timestamps['validUntil'],
      fixture['evidenceDigestSha256Hex'],
      'validation-session-7',
      'reviewer-ops-7',
      timestamps['reviewedAt'],
      'APPROVED',
    ].join('|');
    expect(expectedAttestation, fixture['reviewerAttestationPayload']);

    expect(
      await verifier.verifyEd25519(
        publicKey: reviewerKey!,
        message: utf8.encode(expectedAttestation),
        signature: base64.decode(fixture['reviewerSignatureBase64'] as String),
      ),
      isTrue,
    );
    expect(
      await verifier.verifyEd25519(
        publicKey: reviewerKey,
        message: utf8.encode('$expectedAttestation|tampered'),
        signature: base64.decode(fixture['reviewerSignatureBase64'] as String),
      ),
      isFalse,
    );
  });

  test('Java Instant precision is accepted only when Dart preserves it exactly', () {
    expect(
      ARTrustedCalibrationProfileResolver.isJavaInstantExactlyRepresentable(
        '2026-12-01T00:00:00Z',
      ),
      isTrue,
    );
    expect(
      ARTrustedCalibrationProfileResolver.isJavaInstantExactlyRepresentable(
        '2027-06-01T00:00:00.123Z',
      ),
      isTrue,
    );
    expect(
      ARTrustedCalibrationProfileResolver.isJavaInstantExactlyRepresentable(
        '2026-12-01T00:05:00.123456Z',
      ),
      isTrue,
    );
    expect(
      ARTrustedCalibrationProfileResolver.isJavaInstantExactlyRepresentable(
        '2026-12-01T00:05:00.123456000Z',
      ),
      isFalse,
    );
    expect(
      ARTrustedCalibrationProfileResolver.isJavaInstantExactlyRepresentable(
        '2026-12-01T00:05:00.123456789Z',
      ),
      isFalse,
    );
  });
}
