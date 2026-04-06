import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../shared/theme/app_theme.dart';
import '../../core/supabase_service.dart';
import '../../core/session_crypto.dart';
import '../../shared/widgets/location_request_card.dart';

class ChatScreen extends StatefulWidget {
  final String sessionId;
  const ChatScreen({super.key, required this.sessionId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  late final SessionCrypto _crypto;
  bool _cryptoReady = false;

  @override
  void initState() {
    super.initState();
    _initCrypto();
  }

  Future<void> _initCrypto() async {
    _crypto = SessionCrypto(sessionId: widget.sessionId);
    await _crypto.initiate();

    SupabaseService.providerKeyStream(widget.sessionId).listen((providerKey) async {
      if (providerKey != null && !_cryptoReady) {
        await _crypto.completeHandshake(providerKey);
        if (mounted) setState(() => _cryptoReady = true);
      }
    });
  }

  Future<void> _send() async {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    _inputController.clear();

    final content = _cryptoReady
        ? _crypto.encryptMessage(text)
        : text;

    await SupabaseService.sendMessage(
      sessionId: widget.sessionId,
      content: content,
      sender: 'patient',
    );
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        child: Column(
          children: [

            // HEADER
            Container(
              color: AppTheme.primary,
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Text('Provider', style: TextStyle(color: Colors.white)),
                  const Spacer(),
                  Text(
                    _cryptoReady ? 'Encrypted' : 'Connecting...',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),

            // MESSAGES
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: SupabaseService.messagesStream(widget.sessionId),
                builder: (context, snapshot) {
                  final messages = snapshot.data ?? [];

                  if (messages.isEmpty) {
                    return const Center(child: Text('Waiting for provider...'));
                  }

                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (_scrollController.hasClients) {
                      _scrollController.jumpTo(
                        _scrollController.position.maxScrollExtent,
                      );
                    }
                  });

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(12),
                    itemCount: messages.length,
                    itemBuilder: (context, i) {
                      final msg = messages[i];
                      final isMe = msg['sender'] == 'patient';

                      final isLocationRequest = msg['content']
                          .toString()
                          .contains('Location requested');

                      if (!isMe && isLocationRequest) {
                        return LocationRequestCard(
                          onRespond: (response) async {
                            final content = _cryptoReady
                                ? _crypto.encryptMessage(response)
                                : response;

                            await SupabaseService.sendMessage(
                              sessionId: widget.sessionId,
                              content: content,
                              sender: 'patient',
                            );
                          },
                        );
                      }

                      final content = _cryptoReady && msg['sender'] == 'provider'
                          ? _crypto.decryptMessage(msg['content'] as String)
                          : msg['content'] as String;

                      final time = DateTime.parse(msg['created_at'] as String).toLocal();
                      final timeStr =
                          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Align(
                          alignment:
                              isMe ? Alignment.centerRight : Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 280),
                            child: Column(
                              crossAxisAlignment: isMe
                                  ? CrossAxisAlignment.end
                                  : CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color:
                                        isMe ? AppTheme.primary : Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: isMe
                                        ? null
                                        : Border.all(
                                            color: AppTheme.border,
                                            width: 0.5,
                                          ),
                                  ),
                                  child: Text(
                                    content,
                                    style: GoogleFonts.ebGaramond(
                                      fontSize: 14,
                                      color:
                                          isMe ? Colors.white : AppTheme.ink,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isMe ? '$timeStr · encrypted' : timeStr,
                                  style: GoogleFonts.ebGaramond(
                                    fontSize: 10,
                                    color: AppTheme.ink.withOpacity(0.35),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),

            // INPUT
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Describe your symptoms...',
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}