import 'package:flutter/material.dart';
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
  final _inputController  = TextEditingController();
  final _scrollController = ScrollController();

  late final SessionCrypto _crypto;
  bool _cryptoReady        = false;
  bool _isAtBottom         = true;
  bool _initialScrollDone  = false;

  @override
  void initState() {
    super.initState();
    _initCrypto();
    _scrollController.addListener(_trackScroll);
  }

  Future<void> _initCrypto() async {
    _crypto = SessionCrypto(sessionId: widget.sessionId);

    // Step 1: Generate keypair, publish patient public key
    await _crypto.initiate();

    // Step 2: Listen for provider public key → complete handshake
    SupabaseService.providerKeyStream(widget.sessionId)
        .listen((providerKey) async {
      if (providerKey != null && !_cryptoReady) {
        await _crypto.completeHandshake(providerKey);
        if (mounted) setState(() => _cryptoReady = true);
      }
    });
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
    final text = _inputController.text.trim();
    if (text.isEmpty) return;

    if (!_cryptoReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Secure connection not ready yet — please wait')),
      );
      return;
    }

    _inputController.clear();

    // Encrypt → send → cache plaintext by returned message ID
    final ciphertext = _crypto.encryptMessage(text);
    final messageId  = await SupabaseService.sendMessage(
      sessionId: widget.sessionId,
      content:   ciphertext,
      sender:    'patient',
    );
    _crypto.cacheOwnMessage(messageId, text);
  }

  // Decrypt any message — cache checked first (own messages never re-decrypted)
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
                    icon: const Icon(Icons.arrow_back,
                        color: Colors.white, size: 20),
                    onPressed: () => context.pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 8),
                  const Text('Provider',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Icon(_cryptoReady ? Icons.lock : Icons.lock_open,
                      size: 13, color: Colors.white70),
                  const SizedBox(width: 4),
                  Text(
                    _cryptoReady ? 'End-to-end encrypted' : 'Connecting...',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),

            // ── Location request card (stream-driven) ─────────
            // Separate from message list — appears at top when a request
            // is pending and disappears once responded.
            StreamBuilder<Map<String, dynamic>?>(
              stream: SupabaseService.locationRequestStream(widget.sessionId),
              builder: (context, snapshot) {
                final request = snapshot.data;

                // No pending request — show nothing
                if (request == null || request['responded'] == true) {
                  return const SizedBox.shrink();
                }

                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: LocationRequestCard(
                    sessionId:  widget.sessionId,
                    reason:     request['reason'] as String,
                    reasonNote: request['reason_note'] as String?,
                    onRespond: (response) async {
                      if (!_cryptoReady) return;
                      final encrypted = _crypto.encryptMessage(response);
                      final id = await SupabaseService.sendMessage(
                        sessionId: widget.sessionId,
                        content:   encrypted,
                        sender:    'patient',
                      );
                      _crypto.cacheOwnMessage(id, response);
                    },
                  ),
                );
              },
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
                    return const Center(
                      child: Text('Waiting for provider to join...',
                          style: TextStyle(color: AppTheme.ink)),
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
                        final isMe  = msg['sender'] == 'patient';
                        final content = _displayContent(msg);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Align(
                            alignment: isMe
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 280),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: isMe
                                      ? AppTheme.primary
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color:      Colors.black.withOpacity(0.05),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: Text(content,
                                    style: TextStyle(
                                      color: isMe
                                          ? Colors.white
                                          : AppTheme.ink,
                                      fontSize: 14,
                                    )),
                              ),
                            ),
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller:  _inputController,
                      onSubmitted: (_) => _send(),
                      style: const TextStyle(color: AppTheme.ink),
                      decoration: InputDecoration(
                        hintText: _cryptoReady
                            ? 'Describe your symptoms...'
                            : 'Waiting for secure connection...',
                        hintStyle: const TextStyle(
                            color: Colors.black45, fontSize: 13),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _cryptoReady ? _send : null,
                    icon: Icon(Icons.send,
                        color: _cryptoReady
                            ? AppTheme.primary
                            : Colors.grey),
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