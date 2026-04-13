import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'encryption_service.dart';
import 'supabase_service.dart';

/// Manages the cryptographic state for one Healthbridge session.
///
/// Protocol (ECDH P-256 → HKDF-SHA256 → AES-256-GCM):
///
///   Patient side:
///     1. initiate()          — generates keypair, publishes patient_public_key
///     2. completeHandshake() — receives provider_public_key, derives shared key
///
///   Provider side:
///     1. accept()            — fetches patient_public_key, generates own keypair,
///                              derives shared key, publishes provider_public_key
///
///   Both sides derive the SAME shared key via ECDH math:
///     ECDH(patient_private, provider_public) == ECDH(provider_private, patient_public)
///
///   Messages are then encrypted with AES-256-GCM using that shared key.
///   The server never sees plaintext — only ciphertext + public keys.

class SessionCrypto {
  final String sessionId;
  final _storage = const FlutterSecureStorage();

  Uint8List? _sharedKey;
  String?    _publicKey;

  // ── Local plaintext cache ───────────────────────────────────
  // Stores message_id → plaintext so the sender can display their
  // own messages without re-decrypting (which would fail if key
  // state changes between send and render).
  final Map<String, String> _sentCache = {};

  SessionCrypto({required this.sessionId});

  // ── Patient side ────────────────────────────────────────────

  /// Step 1 (patient): Generate keypair, store private key securely,
  /// publish public key to Supabase so provider can pick it up.
  Future<void> initiate() async {
    final keyPair = EncryptionService.generateKeyPair();
    _publicKey = keyPair['publicKey']!;

    // Private key never leaves device
    await _storage.write(
      key:   'hb_privkey_$sessionId',
      value: keyPair['privateKey'],
    );

    await SupabaseService.publishPublicKey(
      sessionId: sessionId,
      publicKey: _publicKey!,
    );
  }

  /// Step 2 (patient): Called when provider_public_key appears in Supabase.
  /// Derives the shared AES key. After this, encryptMessage/decryptMessage work.
  Future<void> completeHandshake(String providerPublicKey) async {
    final ourPrivateKey = await _storage.read(
      key: 'hb_privkey_$sessionId',
    );

    if (ourPrivateKey == null) {
      throw StateError('Private key not found for session $sessionId — '
          'was initiate() called?');
    }

    _sharedKey = EncryptionService.deriveSharedKey(
      ourPrivateKeyB64:  ourPrivateKey,
      theirPublicKeyB64: providerPublicKey,
    );
  }

  // ── Provider side ───────────────────────────────────────────

  /// Step 1 (provider): Fetch patient public key, generate own keypair,
  /// derive shared key, publish provider public key so patient can complete
  /// their side of the handshake.
  Future<void> accept() async {
    // Fetch patient's public key
    final patientPublicKey = await SupabaseService.fetchPublicKey(sessionId);

    // Generate provider ephemeral keypair
    final keyPair = EncryptionService.generateKeyPair();
    final ourPrivateKey = keyPair['privateKey']!;
    final ourPublicKey  = keyPair['publicKey']!;

    // Derive shared key: ECDH(provider_private, patient_public)
    // This equals ECDH(patient_private, provider_public) on the patient's side
    _sharedKey = EncryptionService.deriveSharedKey(
      ourPrivateKeyB64:  ourPrivateKey,
      theirPublicKeyB64: patientPublicKey,
    );

    // Publish provider public key so patient can complete handshake
    await SupabaseService.publishProviderKey(
      sessionId: sessionId,
      publicKey: ourPublicKey,
    );
  }

  // ── Encrypt / decrypt ───────────────────────────────────────

  /// Encrypt plaintext before sending to Supabase.
  /// Optionally supply a [messageId] to cache the plaintext locally
  /// so the sender can display it without decrypting.
  String encryptMessage(String plaintext, {String? messageId}) {
    _requireKey();
    final ciphertext = EncryptionService.encrypt(_sharedKey!, plaintext);
    if (messageId != null) {
      _sentCache[messageId] = plaintext;
    }
    return ciphertext;
  }

  /// Decrypt a ciphertext message.
  /// If [messageId] is provided and the message is in the local sent-cache,
  /// returns the cached plaintext (avoids a decrypt round-trip for own messages).
  String decryptMessage(String ciphertext, {String? messageId}) {
    _requireKey();

    // Return from cache if available (own sent messages)
    if (messageId != null && _sentCache.containsKey(messageId)) {
      return _sentCache[messageId]!;
    }

    try {
      return EncryptionService.decrypt(_sharedKey!, ciphertext);
    } catch (e) {
      // Decryption failure — surface the error class without crashing
      return '[Unable to decrypt — key mismatch or corrupted message]';
    }
  }

  /// Cache the plaintext for a message the local user just sent.
  /// Call this with the server-assigned message ID right after insert.
  void cacheOwnMessage(String messageId, String plaintext) {
    _sentCache[messageId] = plaintext;
  }

  bool get isReady => _sharedKey != null;

  // ── Cleanup ─────────────────────────────────────────────────

  /// Wipe all key material when the session ends.
  Future<void> dispose() async {
    _sharedKey = null;
    _publicKey = null;
    _sentCache.clear();
    await _storage.delete(key: 'hb_privkey_$sessionId');
  }

  void _requireKey() {
    if (_sharedKey == null) {
      throw StateError(
          'SessionCrypto not ready — handshake not yet complete '
          'for session $sessionId');
    }
  }
}