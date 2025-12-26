import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ride.dart';
import '../models/message.dart';
import '../services/message_service.dart';
import '../widgets/message_bubble.dart';

class ChatPage extends StatefulWidget {
  final Ride ride;
  final String receiverId; // konuştuğumuz kişi

  const ChatPage({
    super.key,
    required this.ride,
    required this.receiverId,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _msgSvc = MessageService();
  final _textCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  Timer? _pollTimer;

  List<Message> _messages = [];
  bool _loading = true;
  bool _sending = false;

  String get _myId => Supabase.instance.client.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _loadMessages();

    // Sayfa açılır açılmaz: bu konuşmada bana gelen unread mesajları okundu yap
    await _markReadSafe();

    // Sohbet açıkken mesajlar otomatik güncellensin (realtime yerine polling)
    _startPolling();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (!mounted) return;

      try {
        final list = await _msgSvc.fetchConversation(
          rideId: widget.ride.id,
          otherUserId: widget.receiverId,
        );

        if (!mounted) return;

        final oldLastId = _messages.isNotEmpty ? _messages.last.id : null;
        final newLastId = list.isNotEmpty ? list.last.id : null;

        if (newLastId != oldLastId) {
          setState(() => _messages = list);
          _scrollToBottom();

          // Yeni mesaj geldiyse okunmadıları okundu yap (rozet için)
          await _markReadSafe();
        }
      } catch (_) {
        // Sessiz geç (bağlantı anlık kopabilir)
      }
    });
  }

  Future<void> _loadMessages() async {
    if (mounted) setState(() => _loading = true);

    try {
      final list = await _msgSvc.fetchConversation(
        rideId: widget.ride.id,
        otherUserId: widget.receiverId,
      );

      if (!mounted) return;
      setState(() => _messages = list);

      _scrollToBottom();

      // Listeyi yenilediysek, görünürken tekrar okundu yapalım (garanti)
      await _markReadSafe();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mesajlar yüklenemedi: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markReadSafe() async {
    try {
      await _msgSvc.markConversationAsRead(
        rideId: widget.ride.id,
        otherUserId: widget.receiverId,
      );
    } catch (_) {
      // kullanıcıyı rahatsız etmeyelim; rozet anlık kalabilir
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendMessage() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);

    try {
      await _msgSvc.sendMessage(
        rideId: widget.ride.id,
        receiverId: widget.receiverId,
        text: text,
      );

      _textCtrl.clear();

      // Stabil: yeniden çek (polling zaten devam ediyor ama hızlı yansısın)
      await _loadMessages();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mesaj gönderilemedi: $e')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.ride;
    final titleRoute = '${r.fromCity} → ${r.toCity}';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Sohbet'),
            Text(
              titleRoute,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadMessages,
                    child: ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 8,
                      ),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final m = _messages[index];
                        final isMe = m.senderId == _myId;

                        final isLast = index == _messages.length - 1;

                        // Sadece benim SON mesajımda göster
                        final statusText = (isMe && isLast)
                            ? (m.isRead ? 'Görüldü' : 'Gönderildi')
                            : null;

                        return MessageBubble(
                          text: m.text,
                          isMe: isMe,
                          time: m.createdAt,
                          statusText: statusText,
                        );
                      },
                    ),
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textCtrl,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(
                        hintText: 'Mesaj yaz...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _sendMessage,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
