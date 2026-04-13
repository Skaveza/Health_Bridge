import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../shared/theme/app_theme.dart';
import '../../core/supabase_service.dart';
import '../../core/session_crypto.dart';
import '../chat/location_request_sheet.dart';

class ProviderChatScreen extends StatefulWidget {
  final String sessionId;
  const ProviderChatScreen({super.key, required this.sessionId});

  @override
  State<ProviderChatScreen> createState() => _ProviderChatScreenState();
}

class _ProviderChatScreenState extends State<ProviderChatScreen> {
  final _inputController  = TextEditingController();
  final _scrollController = ScrollController();

  late final SessionCrypto _crypto;
  bool _cryptoReady        = false;
  bool _isAtBottom         = true;
  bool _initialScrollDone  = false;

  @override
  void initState() {
    super.initState();
    SupabaseService.acceptSession(widget.sessionId);
    _initCrypto();
    _scrollController.addListener(_trackScroll);
  }

  Future<void> _initCrypto() async {
    _crypto = SessionCrypto(sessionId: widget.sessionId);
    // accept() fetches patient public key, derives shared AES key,
    // publishes provider public key so patient can complete handshake.
    await _crypto.accept();
    if (mounted) setState(() => _cryptoReady = true);
  }

  void _trackScroll() {
    if (!_scrollController.hasClients) return;
    final max     = _scrollController.position.maxScrollExtent;
    final current = _scrollController.offset;
    _isAtBottom   = (max - current) < 80;
  }

  void _scrollToBottomSafe() {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    if (!max.isFinite) return;
    _scrollController.animateTo(max,
        duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
  }

  Future<void> _send() async {
    if (!_cryptoReady) return;
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    _inputController.clear();

    // Encrypt → send → cache plaintext by returned message ID
    final ciphertext = _crypto.encryptMessage(text);
    final messageId  = await SupabaseService.sendMessage(
      sessionId: widget.sessionId,
      content:   ciphertext,
      sender:    'provider',
    );
    _crypto.cacheOwnMessage(messageId, text);
  }

  Future<void> _requestLocation() async {
    if (!_cryptoReady) return;
    final sent = await LocationRequestSheet.show(context, widget.sessionId);
    if (sent && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location request sent to patient')),
      );
    }
  }

  // Decrypt any message (own or received) — cache is checked first
  String _displayContent(Map<String, dynamic> msg) {
    if (!_cryptoReady) return '···';
    final raw       = (msg['content'] ?? '') as String;
    final messageId = msg['id'] as String?;
    return _crypto.decryptMessage(raw, messageId: messageId);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_trackScroll);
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

            // ── Header ────────────────────────────────────────
            Container(
              color: AppTheme.primary,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                    onPressed: () => context.pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 8),
                  const Text('Patient',
                      style: TextStyle(color: Colors.white,
                          fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Icon(_cryptoReady ? Icons.lock : Icons.lock_open,
                      size: 13, color: Colors.white70),
                  const SizedBox(width: 4),
                  Text(
                    _cryptoReady ? 'Encrypted' : 'Securing...',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),

            // ── Messages ──────────────────────────────────────
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: SupabaseService.messagesStream(widget.sessionId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final messages = snapshot.data ?? [];
                  if (messages.isEmpty) {
                    return Center(
                      child: Text('Waiting for patient...',
                          style: GoogleFonts.ebGaramond(color: AppTheme.ink)),
                    );
                  }

                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!_initialScrollDone) {
                      _initialScrollDone = true;
                      _scrollToBottomSafe();
                    } else if (_isAtBottom) {
                      _scrollToBottomSafe();
                    }
                  });

                  return NotificationListener<ScrollNotification>(
                    onNotification: (_) { _trackScroll(); return false; },
                    child: ListView.builder(
                      controller: _scrollController,
                      padding:    const EdgeInsets.all(12),
                      itemCount:  messages.length,
                      itemBuilder: (context, i) {
                        final msg   = messages[i];
                        final isMe  = msg['sender'] == 'provider';
                        final content = _displayContent(msg);

                        return Align(
                          alignment: isMe
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin:      const EdgeInsets.only(bottom: 10),
                            padding:     const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            constraints: const BoxConstraints(maxWidth: 280),
                            decoration: BoxDecoration(
                              color: isMe ? AppTheme.primary : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color:      Colors.black.withOpacity(0.05),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Text(content,
                                style: GoogleFonts.ebGaramond(
                                  color: isMe ? Colors.white : AppTheme.ink,
                                )),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),

            // ── Input ─────────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Row(
                children: [
                  // Location request button — opens reason picker sheet
                  IconButton(
                    icon: Icon(Icons.location_on_outlined,
                        color: _cryptoReady
                            ? AppTheme.primary
                            : Colors.grey),
                    onPressed: _cryptoReady ? _requestLocation : null,
                    tooltip: 'Request patient location',
                  ),
                  Expanded(
                    child: TextField(
                      controller:  _inputController,
                      enabled:     _cryptoReady,
                      onSubmitted: (_) => _send(),
                      style: TextStyle(color: AppTheme.ink),
                      decoration: InputDecoration(
                        hintText: _cryptoReady
                            ? 'Type message...'
                            : 'Securing connection...',
                        hintStyle: TextStyle(
                            color: AppTheme.ink.withOpacity(0.4),
                            fontSize: 13),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _cryptoReady ? _send : null,
                    icon: Icon(Icons.send,
                        color: _cryptoReady ? AppTheme.primary : Colors.grey),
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