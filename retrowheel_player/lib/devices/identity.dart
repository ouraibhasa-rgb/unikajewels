import 'dart:convert';

import 'package:crypto/crypto.dart' as hash;
import 'package:cryptography/cryptography.dart';

/// A device's long-term identity: an Ed25519 key pair. The device id is a
/// fingerprint of the public key, so an approval is bound to the key, not
/// to a name that anyone could claim.
class DeviceIdentity {
  DeviceIdentity._(this._pair, this.publicKey);

  final SimpleKeyPair _pair;
  final List<int> publicKey;
  static final _alg = Ed25519();

  static Future<DeviceIdentity> generate() async {
    final kp = await _alg.newKeyPair();
    final pub = (await kp.extractPublicKey()).bytes;
    return DeviceIdentity._(kp, pub);
  }

  static Future<DeviceIdentity> fromSeed(List<int> seed) async {
    final kp = await _alg.newKeyPairFromSeed(seed);
    final pub = (await kp.extractPublicKey()).bytes;
    return DeviceIdentity._(kp, pub);
  }

  Future<List<int>> seed() => _pair.extractPrivateKeyBytes();

  String get id => fingerprint(publicKey);
  String get publicKeyB64 => base64Url.encode(publicKey);

  /// Short, human-comparable fingerprint shown during approval.
  static String fingerprint(List<int> pub) {
    final d = hash.sha256.convert(pub).toString();
    return 'dev_${d.substring(0, 20)}';
  }

  static String display(String id) {
    final h = id.replaceFirst('dev_', '').toUpperCase();
    return [for (var i = 0; i < 12 && i < h.length; i += 4) h.substring(i, i + 4)].join('-');
  }

  Future<String> sign(List<int> message) async => base64Url.encode((await _alg.sign(message, keyPair: _pair)).bytes);

  static Future<bool> verify(List<int> message, String signatureB64, List<int> publicKey) async {
    try {
      final sig = Signature(base64Url.decode(signatureB64), publicKey: SimplePublicKey(publicKey, type: KeyPairType.ed25519));
      return await _alg.verify(message, signature: sig);
    } catch (_) {
      return false;
    }
  }
}

/// Canonical string a device signs for each authenticated request.
List<int> requestSigningBytes(String method, String path, int timeMs, String nonce, List<int> body) =>
    utf8.encode('RW1\n${method.toUpperCase()}\n$path\n$timeMs\n$nonce\n${hash.sha256.convert(body)}');
