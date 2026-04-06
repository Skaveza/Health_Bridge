import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../shared/theme/app_theme.dart';
import '../../core/supabase_service.dart';
import '../../core/session_crypto.dart';

class ProviderChatScreen extends StatefulWidget {
  final String sessionId;
  const ProviderChatScreen({super.key, required this.sessionId});

  @override
  State<ProviderChatScreen> createState() => _ProviderChatScreenState();
}

class _ProviderChatScreenState extends State<ProviderChatScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  late final SessionCrypto _crypto;
  bool _cryptoReady = false;

  @override
  void initState() {
    super.initState();
    SupabaseService.acceptSession(widget.sessionId);
    _initCrypto();
  }

  Future<void> _initCrypto() async {
    _crypto = SessionCrypto(sessionId: widget.sessionId);
    await _crypto.accept();
    if (mounted) setState(() => _cryptoReady = true);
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
      sender: 'provider',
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  InkWell(
                    onTap: () => context.go('/provider/queue'),
                    child: const Icon(Icons.arrow_back_ios, color: Colors.white54, size: 16),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Session #${widget.sessionId}',
                      style: GoogleFonts.ebGaramond(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Text(
                    _cryptoReady ? 'Encrypted' : 'Securing...',
                    style: GoogleFonts.ebGaramond(
                      fontSize: 10,
                      color: AppTheme.encGreen,
                    ),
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
                    return Center(
                      child: Text(
                        'Waiting for patient...',
                        style: GoogleFonts.ebGaramond(),
                      ),
                    );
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
                      final isMe = msg['sender'] == 'provider';

                      final content = _cryptoReady && msg['sender'] == 'patient'
                          ? _crypto.decryptMessage(msg['content'])
                          : msg['content'];

                      return Align(
                        alignment:
                            isMe ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isMe ? AppTheme.primary : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            content,
                            style: GoogleFonts.ebGaramond(
                              color: isMe ? Colors.white : AppTheme.ink,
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
                        hintText: 'Type message...',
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