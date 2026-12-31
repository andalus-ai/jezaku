import 'dart:convert';

import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const publicKeyHex =
      'd75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a';
  const signatureHex =
      'e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e06522490155'
      '5fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b';

  List<int> hex(String value) => List<int>.generate(
        value.length ~/ 2,
        (index) => int.parse(value.substring(index * 2, index * 2 + 2), radix: 16),
      );

  group('ARCryptographyEd25519Verifier', () {
    final verifier = ARCryptographyEd25519Verifier();

    test('accepts RFC 8032 Ed25519 known-answer vector (empty message)', () async {
      expect(
        await verifier.verifyEd25519(
          publicKey: hex(publicKeyHex),
          message: const [],
          signature: hex(signatureHex),
        ),
        isTrue,
      );
    });

    test('rejects a modified message', () async {
      expect(
        await verifier.verifyEd25519(
          publicKey: hex(publicKeyHex),
          message: utf8.encode('tampered'),
          signature: hex(signatureHex),
        ),
        isFalse,
      );
    });

    test('rejects a modified signature', () async {
      final signature = hex(signatureHex)..[0] ^= 1;
      expect(
        await verifier.verifyEd25519(
          publicKey: hex(publicKeyHex),
          message: const [],
          signature: signature,
        ),
        isFalse,
      );
    });

    test('rejects malformed public key and signature lengths', () async {
      expect(
        await verifier.verifyEd25519(
          publicKey: [1], message: const [], signature: hex(signatureHex),
        ),
        isFalse,
      );
      expect(
        await verifier.verifyEd25519(
          publicKey: hex(publicKeyHex), message: const [], signature: [1],
        ),
        isFalse,
      );
    });

    test('Base64 raw-key decoder requires exactly 32 bytes', () {
      expect(
        ARCryptographyEd25519Verifier.decodeRawPublicKey(
          base64.encode(hex(publicKeyHex)),
        ),
        hex(publicKeyHex),
      );
      final spkiPrefix = [0x30, 0x2a, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70, 0x03, 0x21, 0x00];
      expect(
        ARCryptographyEd25519Verifier.decodeRawPublicKey(
          base64.encode([...spkiPrefix, ...hex(publicKeyHex)]),
        ),
        hex(publicKeyHex),
      );
      expect(ARCryptographyEd25519Verifier.decodeRawPublicKey('AA=='), isNull);
      expect(ARCryptographyEd25519Verifier.decodeRawPublicKey('not base64!'), isNull);
    });
  });
}
