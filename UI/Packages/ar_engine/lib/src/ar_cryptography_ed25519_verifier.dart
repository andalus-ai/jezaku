import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import 'ar_trusted_calibration_profile_resolver.dart';

/// Concrete Ed25519 verifier for S25 calibration publisher and reviewer proofs.
///
/// Public keys are raw 32-byte Ed25519 keys (the decoded payload of the
/// backend's X.509 SubjectPublicKeyInfo key after the host has provisioned
/// and pinned the trust manifest). Signatures are the standard 64-byte
/// Ed25519 encoding. Verification is asynchronous and fails closed.
class ARCryptographyEd25519Verifier
    implements ARCalibrationPackageSignatureVerifier {
  ARCryptographyEd25519Verifier({Ed25519? algorithm})
      : _algorithm = algorithm ?? Ed25519();

  final Ed25519 _algorithm;

  @override
  Future<bool> verifyEd25519({
    required List<int> publicKey,
    required List<int> message,
    required List<int> signature,
  }) async {
    if (publicKey.length != 32 || signature.length != 64 ||
        publicKey.any((byte) => byte < 0 || byte > 255) ||
        signature.any((byte) => byte < 0 || byte > 255) ||
        message.any((byte) => byte < 0 || byte > 255)) {
      return false;
    }
    try {
      final key = SimplePublicKey(
        List<int>.unmodifiable(publicKey),
        type: KeyPairType.ed25519,
      );
      return await _algorithm.verify(
        List<int>.unmodifiable(message),
        signature: Signature(
          List<int>.unmodifiable(signature),
          publicKey: key,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  /// Decodes Base64 raw Ed25519 bytes or the exact 44-byte DER
  /// SubjectPublicKeyInfo representation used by the S25 backend trust store.
  static List<int>? decodeRawPublicKey(String encoded) {
    const spkiPrefix = [0x30, 0x2a, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70, 0x03, 0x21, 0x00];
    try {
      final bytes = base64.decode(encoded);
      if (bytes.length == 32) return List<int>.unmodifiable(bytes);
      if (bytes.length == 44 && List.generate(12, (i) => bytes[i] == spkiPrefix[i]).every((v) => v)) {
        return List<int>.unmodifiable(bytes.sublist(12));
      }
      return null;
    } on FormatException {
      return null;
    }
  }
}
