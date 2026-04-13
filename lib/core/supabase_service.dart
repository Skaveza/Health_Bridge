import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:math';

final supabase = Supabase.instance.client;

class SupabaseService {

  // ── Session management ───────────────────────────────────────

  static String generateSessionId() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    final chars = List.generate(
      6,
      (_) => alphabet[random.nextInt(alphabet.length)],
    );
    return '${chars.sublist(0, 3).join()}-${chars.sublist(3).join()}';
  }

  static Future<String> createSession(String urgency) async {
    final sessionId = generateSessionId();
    await supabase.from('sessions').insert({
      'id':         sessionId,
      'urgency':    urgency,
      'status':     'waiting',
      'created_at': DateTime.now().toIso8601String(),
    });
    return sessionId;
  }

  /// Accept session and link the authenticated provider's ID.
  static Future<void> acceptSession(String sessionId) async {
    final providerId = supabase.auth.currentUser?.id;
    await supabase.from('sessions').update({
      'status':      'active',
      'provider_id': providerId,
      'accepted_at': DateTime.now().toIso8601String(),
    }).eq('id', sessionId);
  }

  static Future<void> closeSession(String sessionId) async {
    await supabase.from('sessions').update({
      'status':    'closed',
      'closed_at': DateTime.now().toIso8601String(),
    }).eq('id', sessionId);
  }

  // ── Messaging ────────────────────────────────────────────────

  static Future<String> sendMessage({
    required String sessionId,
    required String content,
    required String sender,
  }) async {
    final response = await supabase.from('messages').insert({
      'session_id': sessionId,
      'content':    content,
      'sender':     sender,
    }).select('id').single();
    return response['id'] as String;
  }

  static Stream<List<Map<String, dynamic>>> messagesStream(String sessionId) {
    return supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('session_id', sessionId)
        .order('created_at');
  }

  // ── Session streams ──────────────────────────────────────────

  static Stream<List<Map<String, dynamic>>> sessionsStream() {
    return supabase
        .from('sessions')
        .stream(primaryKey: ['id'])
        .order('created_at');
  }

  static Future<List<Map<String, dynamic>>> getWaitingSessions() async {
    final data = await supabase
        .from('sessions')
        .select()
        .eq('status', 'waiting')
        .order('created_at');
    return List<Map<String, dynamic>>.from(data);
  }

  // ── Provider identity ────────────────────────────────────────

  /// Returns the verified provider + organisation info linked to a session.
  /// Patient chat screen uses this to display the verified badge.
  static Future<Map<String, dynamic>?> fetchSessionProviderIdentity(
      String sessionId) async {
    final session = await supabase
        .from('sessions')
        .select('provider_id')
        .eq('id', sessionId)
        .maybeSingle();

    final providerId = session?['provider_id'] as String?;
    if (providerId == null) return null;

    final provider = await supabase
        .from('providers')
        .select('full_name, role, organisation_id')
        .eq('id', providerId)
        .maybeSingle();

    if (provider == null) return null;

    final org = await supabase
        .from('organisations')
        .select('name, type, country, verified')
        .eq('id', provider['organisation_id'])
        .maybeSingle();

    return {
      'provider_name': provider['full_name'],
      'provider_role': provider['role'],
      'org_name':      org?['name'],
      'org_type':      org?['type'],
      'org_country':   org?['country'],
      'org_verified':  org?['verified'] ?? false,
    };
  }

  // ── Location requests ────────────────────────────────────────

  /// Provider calls this. Enforced one-per-session by DB unique constraint.
  /// Returns false if a request already exists.
  static Future<bool> requestLocation({
    required String sessionId,
    required String reason,
    String? reasonNote,
  }) async {
    try {
      await supabase.from('location_requests').insert({
        'session_id':  sessionId,
        'reason':      reason,
        'reason_note': reasonNote,
      });
      return true;
    } catch (_) {
      return false; // unique constraint = already requested
    }
  }

  static Future<void> markLocationResponded(String sessionId) async {
    await supabase
        .from('location_requests')
        .update({'responded': true})
        .eq('session_id', sessionId);
  }

  /// Patient listens to this stream to know when a location request arrives.
  static Stream<Map<String, dynamic>?> locationRequestStream(
      String sessionId) {
    return supabase
        .from('location_requests')
        .stream(primaryKey: ['id'])
        .eq('session_id', sessionId)
        .map((rows) => rows.isEmpty ? null : rows.first);
  }

  // ── Key exchange ─────────────────────────────────────────────

  static Future<void> publishPublicKey({
    required String sessionId,
    required String publicKey,
  }) async {
    await supabase.from('key_exchange').upsert({
      'session_id':  sessionId,
      'patient_key': publicKey,
      'updated_at':  DateTime.now().toIso8601String(),
    });
  }

  static Future<void> publishProviderKey({
    required String sessionId,
    required String publicKey,
  }) async {
    await supabase.from('key_exchange').update({
      'provider_key': publicKey,
      'updated_at':   DateTime.now().toIso8601String(),
    }).eq('session_id', sessionId);
  }

  static Future<String> fetchPublicKey(String sessionId) async {
    final data = await supabase
        .from('key_exchange')
        .select('patient_key')
        .eq('session_id', sessionId)
        .single();
    return data['patient_key'] as String;
  }

  static Stream<String?> providerKeyStream(String sessionId) {
    return supabase
        .from('key_exchange')
        .stream(primaryKey: ['session_id'])
        .eq('session_id', sessionId)
        .map((rows) =>
            rows.isEmpty ? null : rows.first['provider_key'] as String?);
  }

  // ── Push tokens ──────────────────────────────────────────────

  static Future<void> registerPushToken({
    required String userId,
    required String token,
    required String platform,
  }) async {
    await supabase.from('push_tokens').upsert({
      'user_id':    userId,
      'token':      token,
      'platform':   platform,
      'updated_at': DateTime.now().toIso8601String(),
    }, onConflict: 'user_id');
  }

  static Future<void> unregisterPushToken(String userId) async {
    await supabase.from('push_tokens').delete().eq('user_id', userId);
  }
}