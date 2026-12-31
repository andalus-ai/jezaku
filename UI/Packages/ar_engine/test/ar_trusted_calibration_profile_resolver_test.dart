import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

class _AcceptVerifier implements ARCalibrationPackageSignatureVerifier {
  @override
  Future<bool> verifyEd25519({required List<int> publicKey, required List<int> message, required List<int> signature}) async => publicKey.length == 32 && signature.length == 64 && message.isNotEmpty;
}

void main() {
  test('signature verifier contract requires Ed25519-sized key and signature', () async {
    expect(await _AcceptVerifier().verifyEd25519(publicKey: List.filled(32, 1), message: [1], signature: List.filled(64, 2)), isTrue);
    expect(await _AcceptVerifier().verifyEd25519(publicKey: [1], message: [1], signature: [2]), isFalse);
  });
}
