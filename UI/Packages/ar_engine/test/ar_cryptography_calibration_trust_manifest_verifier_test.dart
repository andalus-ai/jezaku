import 'dart:convert';

import 'package:ar_engine/ar_engine.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('verifies canonical manifest bytes with independently pinned root', () async {
    final algorithm = Ed25519();
    final seed = List<int>.generate(32, (i) => i + 1);
    final keyPair = await algorithm.newKeyPairFromSeed(seed);
    final publicKey = await keyPair.extractPublicKey();
    const payload = 'JEZAKU-CALIBRATION-TRUST-MANIFEST-V1\\n1\\n2026-12-30T08:00:00.000Z\\n2027-01-02T00:00:00.000Z\\noffline-root\\npublisher|key|publisher|active|2026-12-01T00:00:00.000Z|2027-01-01T00:00:00.000Z||';
    final signature = await algorithm.sign(utf8.encode(payload), keyPair: keyPair);
    final verifier = ARCryptographyCalibrationTrustManifestVerifier(pinnedRootKeyId: 'offline-root', pinnedRootPublicKeyBase64: base64.encode(publicKey.bytes));
    expect(await verifier.verify(pinnedRootKeyId: 'offline-root', canonicalPayload: payload, signature: base64.encode(signature.bytes)), isTrue);
    expect(await verifier.verify(pinnedRootKeyId: 'substituted-root', canonicalPayload: payload, signature: base64.encode(signature.bytes)), isFalse);
    expect(await verifier.verify(pinnedRootKeyId: 'offline-root', canonicalPayload: '$payload\\ntampered', signature: base64.encode(signature.bytes)), isFalse);
    expect(await verifier.verify(pinnedRootKeyId: 'offline-root', canonicalPayload: payload, signature: 'malformed'), isFalse);
  });
}
