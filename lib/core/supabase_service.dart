import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:math';

final supabase = Supabase.instance.client;

class SupabaseService {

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

  static Future<void> acceptSession(String sessionId) async {
    await supabase.from('sessions').update({
      'status':      'active',
      'accepted_at': DateTime.now().toIso8601String(),
    }).eq('id', sessionId);
  }

  static Future<void> closeSession(String sessionId) async {
    await supabase.from('sessions').update({
      'status':    'closed',
      'closed_at': DateTime.now().toIso8601String(),
    }).eq('id', sessionId);
  }

  static Future<void> sendMessage({
    required String sessionId,
    required String content,
    required String sender,
  }) async {
    await supabase.from('messages').insert({
      'session_id': sessionId,
      'content':    content,
      'sender':     sender,
    });
  }

  static Stream<List<Map<String, dynamic>>> messagesStream(
      String sessionId) {
    return supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('session_id', sessionId)
        .order('created_at');
  }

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

/// Publish patient's public key for key exchange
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

/// Publish provider's public key for key exchange
static Future<void> publishProviderKey({
  required String sessionId,
  required String publicKey,
}) async {
  await supabase.from('key_exchange').update({
    'provider_key': publicKey,
    'updated_at':   DateTime.now().toIso8601String(),
  }).eq('session_id', sessionId);
}

/// Fetch the patient's public key
static Future<String> fetchPublicKey(String sessionId) async {
  final data = await supabase
      .from('key_exchange')
      .select('patient_key')
      .eq('session_id', sessionId)
      .single();
  return data['patient_key'] as String;
}

/// Stream provider key (patient listens for this to complete handshake)
static Stream<String?> providerKeyStream(String sessionId) {
  return supabase
      .from('key_exchange')
      .stream(primaryKey: ['session_id'])
      .eq('session_id', sessionId)
      .map((rows) => rows.isEmpty ? null : rows.first['provider_key'] as String?);
}
}
