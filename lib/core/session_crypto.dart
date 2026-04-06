import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'encryption_service.dart';
import 'supabase_service.dart';

/// Manages the cryptographic state for one Healthbridge session.
///
/// Lifecycle:
///   1. initiate()  — patient generates keypair, publishes public key
///   2. accept()    — provider fetches patient public key, derives shared key
///   3. encryptMessage() / decryptMessage() — encrypt/decrypt chat messages
///   4. dispose()   — clears key material from memory

class SessionCrypto {
  final String sessionId;
  final _storage = const FlutterSecureStorage();

  Uint8List? _sharedKey;
  String?    _publicKey;

  SessionCrypto({required this.sessionId});

  // ── Patient side ────────────────────────────────────────────

  /// Called when patient completes triage.
  /// Generates keypair, stores private key securely,
  /// publishes public key to Supabase.
  Future<void> initiate() async {
    final keyPair = EncryptionService.generateKeyPair();
    _publicKey = keyPair['publicKey']!;

    // Store private key in secure storage (never leaves device)
    await _storage.write(
      key:   'hb_privkey_$sessionId',
      value: keyPair['privateKey'],
    );

    // Publish public key to Supabase
    await SupabaseService.publishPublicKey(
      sessionId: sessionId,
      publicKey: _publicKey!,
    );
  }

  /// Called when provider opens a session.
  /// Fetches patient public key, derives shared AES key.
  Future<void> accept() async {
    // Generate our own keypair
    final keyPair       = EncryptionService.generateKeyPair();
    final ourPrivateKey = keyPair['privateKey']!;
    final ourPublicKey  = keyPair['publicKey']!;

    // Fetch patient's public key from Supabase
    final theirPublicKey = await SupabaseService.fetchPublicKey(sessionId);

    // Derive shared key
    _sharedKey = EncryptionService.deriveSharedKey(
      ourPrivateKeyB64:   ourPrivateKey,
      theirPublicKeyB64:  theirPublicKey,
    );

    // Send our public key so patient can derive the same shared key
    await SupabaseService.publishProviderKey(
      sessionId: sessionId,
      publicKey: ourPublicKey,
    );
  }

  /// Called on patient side after provider publishes their key.
  Future<void> completeHandshake(String providerPublicKey) async {
    final ourPrivateKey = await _storage.read(
      key: 'hb_privkey_$sessionId',
    );
    if (ourPrivateKey == null) {
      throw StateError('Private key not found for session $sessionId');
    }

    _sharedKey = EncryptionService.deriveSharedKey(
      ourPrivateKeyB64:  ourPrivateKey,
      theirPublicKeyB64: providerPublicKey,
    );
  }

  // ── Encrypt / decrypt ───────────────────────────────────────

  /// Encrypt a plaintext message before sending to Supabase.
  String encryptMessage(String plaintext) {
    _requireKey();
    return EncryptionService.encrypt(_sharedKey!, plaintext);
  }

  /// Decrypt a ciphertext message received from Supabase.
  String decryptMessage(String ciphertext) {
    _requireKey();
    try {
      return EncryptionService.decrypt(_sharedKey!, ciphertext);
    } catch (_) {
      // Decryption failure — return placeholder, never crash
      return '[Encrypted message — unable to decrypt]';
    }
  }

  bool get isReady => _sharedKey != null;

  // ── Cleanup ─────────────────────────────────────────────────

  /// Wipe key material when session ends.
  Future<void> dispose() async {
    _sharedKey = null;
    _publicKey = null;
    await _storage.delete(key: 'hb_privkey_$sessionId');
  }

  void _requireKey() {
    if (_sharedKey == null) {
      throw StateError('Session crypto not ready — handshake incomplete');
    }
  }
}