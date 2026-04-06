import 'dart:math';
import 'dart:typed_data';
import 'dart:convert';
import 'package:pointycastle/export.dart';

/// Healthbridge E2E encryption service
/// Protocol: ECDH (P-256) key agreement → HKDF-SHA256 → AES-256-GCM
///
/// Security properties:
/// - Forward secrecy: ephemeral keys generated per session
/// - Authenticated encryption: AES-GCM includes integrity check
/// - Zero server trust: server stores only public keys + ciphertext
/// - Open source safe: security from math, not obscurity

class EncryptionService {

  // ── Key generation ──────────────────────────────────────────

  /// Generate an ephemeral ECDH key pair for this session.
  /// Returns {publicKey, privateKey} as base64 strings.
  static Map<String, String> generateKeyPair() {
    final secureRandom = FortunaRandom();
    final seedSource = Random.secure();
    final seeds = List<int>.generate(32, (_) => seedSource.nextInt(256));
    secureRandom.seed(KeyParameter(Uint8List.fromList(seeds)));

    final keyGen = ECKeyGenerator()
      ..init(ParametersWithRandom(
        ECKeyGeneratorParameters(ECCurve_prime256v1()),
        secureRandom,
      ));

    final pair      = keyGen.generateKeyPair();
    final publicKey  = pair.publicKey  as ECPublicKey;
    final privateKey = pair.privateKey as ECPrivateKey;

    // Encode public key as uncompressed point (04 || x || y)
    final pubBytes = _encodePublicKey(publicKey);
    // Encode private key as big integer bytes
    final privBytes = _bigIntToBytes(privateKey.d!, 32);

    return {
      'publicKey':  base64Encode(pubBytes),
      'privateKey': base64Encode(privBytes),
    };
  }

  // ── Key agreement ───────────────────────────────────────────

  /// Derive a shared AES-256-GCM key from our private key and
  /// the peer's public key using ECDH + HKDF-SHA256.
  static Uint8List deriveSharedKey({
    required String ourPrivateKeyB64,
    required String theirPublicKeyB64,
  }) {
    final privBytes = base64Decode(ourPrivateKeyB64);
    final pubBytes  = base64Decode(theirPublicKeyB64);

    // Reconstruct keys
    final curve      = ECCurve_prime256v1();
    final privateKey = ECPrivateKey(_bytesToBigInt(privBytes), curve);
    final publicKey  = _decodePublicKey(pubBytes, curve);

    // ECDH: compute shared point
    final agreement = ECDHBasicAgreement()
      ..init(privateKey);
    final sharedSecret = agreement.calculateAgreement(publicKey);
    final sharedBytes  = _bigIntToBytes(sharedSecret, 32);

    // HKDF-SHA256: derive AES key from shared secret
    return _hkdf(
      ikm:  sharedBytes,
      info: utf8.encode('healthbridge-v1'),
      length: 32,
    );
  }

  // ── Encryption ──────────────────────────────────────────────

  /// Encrypt plaintext with AES-256-GCM.
  /// Returns base64( IV(12) || ciphertext || tag(16) )
  static String encrypt(Uint8List aesKey, String plaintext) {
    // Generate random 96-bit IV (recommended for GCM)
    final iv = _randomBytes(12);

    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(KeyParameter(aesKey), 128, iv, Uint8List(0)),
      );

    final input      = utf8.encode(plaintext);
    final output     = Uint8List(cipher.getOutputSize(input.length));
    var   offset     = 0;
    offset += cipher.processBytes(
        Uint8List.fromList(input), 0, input.length, output, offset);
    cipher.doFinal(output, offset);

    // Prepend IV to ciphertext+tag
    final combined = Uint8List(12 + output.length);
    combined.setRange(0, 12, iv);
    combined.setRange(12, combined.length, output);

    return base64Encode(combined);
  }

  /// Decrypt a base64 payload produced by encrypt().
  static String decrypt(Uint8List aesKey, String payloadB64) {
    final combined = base64Decode(payloadB64);
    final iv         = combined.sublist(0, 12);
    final ciphertext = combined.sublist(12);

    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        false,
        AEADParameters(KeyParameter(aesKey), 128, iv, Uint8List(0)),
      );

    final output = Uint8List(cipher.getOutputSize(ciphertext.length));
    var   offset = 0;
    offset += cipher.processBytes(
        ciphertext, 0, ciphertext.length, output, offset);
    cipher.doFinal(output, offset);

    return utf8.decode(output);
  }

  // ── Session key storage ─────────────────────────────────────

  /// Serialize an AES key to base64 for temporary in-memory storage.
  static String keyToBase64(Uint8List key) => base64Encode(key);

  /// Deserialize an AES key from base64.
  static Uint8List keyFromBase64(String b64) => base64Decode(b64);

  // ── Internal helpers ────────────────────────────────────────

  static Uint8List _randomBytes(int count) {
    final rng   = Random.secure();
    return Uint8List.fromList(
        List.generate(count, (_) => rng.nextInt(256)));
  }

  static Uint8List _encodePublicKey(ECPublicKey key) {
    final q = key.Q!;
    final x = _bigIntToBytes(q.x!.toBigInteger()!, 32);
    final y = _bigIntToBytes(q.y!.toBigInteger()!, 32);
    return Uint8List.fromList([0x04, ...x, ...y]);
  }

  static ECPublicKey _decodePublicKey(Uint8List bytes, ECDomainParameters curve) {
    // Uncompressed point: 04 || x(32) || y(32)
    final x = _bytesToBigInt(bytes.sublist(1, 33));
    final y = _bytesToBigInt(bytes.sublist(33, 65));
    final point = curve.curve.createPoint(x, y);
    return ECPublicKey(point, curve);
  }

  static Uint8List _bigIntToBytes(BigInt number, int length) {
    final hex = number.toRadixString(16).padLeft(length * 2, '0');
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return bytes;
  }

  static BigInt _bytesToBigInt(Uint8List bytes) {
    return BigInt.parse(
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
      radix: 16,
    );
  }

  /// HKDF-SHA256: extract + expand
  static Uint8List _hkdf({
    required Uint8List ikm,
    required List<int> info,
    required int length,
  }) {
    // Extract: PRK = HMAC-SHA256(salt=zeros, ikm)
    final salt = Uint8List(32);
    final prk  = _hmacSha256(salt, ikm);

    // Expand: T(1) = HMAC-SHA256(PRK, info || 0x01)
    final expand = _hmacSha256(prk,
        Uint8List.fromList([...info, 0x01]));

    return expand.sublist(0, length);
  }

  static Uint8List _hmacSha256(Uint8List key, Uint8List data) {
    final mac = HMac(SHA256Digest(), 64)
      ..init(KeyParameter(key));
    return mac.process(data);
  }
}