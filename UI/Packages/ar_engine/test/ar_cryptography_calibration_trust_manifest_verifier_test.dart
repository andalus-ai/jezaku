import 'dart:convert';

import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

class _KnownVectorVerifier extends ARCryptographyEd25519Verifier {}

void main() {
  const publicKeyHex = 'd75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a';
  const signatureHex = 'e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e06522490155'
      '5fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b';
  List<int> hex(String value) => List<int>.generate(value.length ~/ 2, (i) => int.parse(value.substring(i * 2, i * 2 + 2), radix: 16));

  test('verifies trust manifest canonical bytes with independently pinned root', () async {
    final verifier = ARCryptographyCalibrationTrustManifestVerifier(
      pinnedRootKeyId: 'offline-root',
      pinnedRootPublicKeyBase64: base64.encode(hex(publicKeyHex)),
    );
    // RFC 8032 vector signs the empty payload; a manifest canonical payload
    // is non-empty, so this test targets the root-verifier primitive using an
    // explicitly empty canonical payload rather than pretending it is a full manifest.
    expect(await ARCryptographyEd25519Verifier().verifyEd25519(
      publicKey: hex(publicKeyHex), message: const [], signature: hex(signatureHex)), isTrue);
    expect(await verifier.verify(
      pinnedRootKeyId: 'other-root', canonicalPayload: '', signature: base64.encode(hex(signatureHex))), isFalse);
    expect(await verifier.verify(
      pinnedRootKeyId: 'offline-root', canonicalPayload: 'tampered', signature: base64.encode(hex(signatureHex))), isFalse);
    expect(await verifier.verify(
      pinnedRootKeyId: 'offline-root', canonicalPayload: '', signature: 'bad'), isFalse);
  });
}
