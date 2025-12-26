import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/message_service.dart';
import '../services/ride_service.dart';
import 'chat_page.dart';

class MyMessagesPage extends StatefulWidget {
  const MyMessagesPage({super.key});

  @override
  State<MyMessagesPage> createState() => _MyMessagesPageState();
}

class _MyMessagesPageState extends State<MyMessagesPage> {
  final _msgSvc = MessageService();
  final _rideSvc = RideService();
  final _c = Supabase.instance.client;

  bool _loading = true;
  List<_ConversationVm> _conversations = [];

  Timer? _pollTimer;

  String get _myId => _c.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    _loadConversations(showLoading: true);
    _startPolling();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (!mounted) return;

      try {
        // loading spinner göstermeden arkaplanda yenile
        await _loadConversations(showLoading: false);
      } catch (_) {
        // sessiz geç
      }
    });
  }

  Future<void> _loadConversations({required bool showLoading}) async {
    if (showLoading && mounted) setState(() => _loading = true);

    try {
      final messages = await _msgSvc.fetchAllMyMessages();

      if (messages.isEmpty) {
        if (!mounted) return;
        setState(() => _conversations = []);
        return;
      }

      // 1) Konuşma gruplama: rideId + otherUserId
      final Map<String, _ConversationVm> map = {};

      for (final m in messages) {
        final otherId = (m.senderId == _myId) ? m.receiverId : m.senderId;
        final key = '${m.rideId}|$otherId';

        final isIncomingUnread = (m.receiverId == _myId) && (!m.isRead);

        final existing = map[key];

        if (existing == null) {
          map[key] = _ConversationVm(
            rideId: m.rideId,
            otherUserId: otherId,
            lastText: m.text,
            lastTime: m.createdAt,
            unreadCount: isIncomingUnread ? 1 : 0,
          );
        } else {
          // Son mesajı güncelle
          if (m.createdAt.isAfter(existing.lastTime)) {
            existing.lastText = m.text;
            existing.lastTime = m.createdAt;
          }
          // Okunmamış say
          if (isIncomingUnread) {
            existing.unreadCount += 1;
          }
        }
      }

      final convList = map.values.toList();

      // 2) Ride title'ları (cache)
      final rideTitleMap = <String, String>{};
      for (final c in convList) {
        if (rideTitleMap.containsKey(c.rideId)) continue;
        try {
          final ride = await _rideSvc.getRideById(c.rideId);
          rideTitleMap[c.rideId] = '${ride.fromCity} → ${ride.toCity}';
        } catch (_) {
          rideTitleMap[c.rideId] = 'Yolculuk';
        }
      }

      // 3) Kullanıcı adları (profiles cache)
      final userNameMap = <String, String>{};
      for (final c in convList) {
        if (userNameMap.containsKey(c.otherUserId)) continue;

        try {
          final res = await _c
              .from('profiles')
              .select('full_name, username')
              .eq('id', c.otherUserId)
              .maybeSingle();

          String displayName = 'İsimsiz';

          if (res != null) {
            final fullName = (res['full_name'] as String?)?.trim() ?? '';
            final username = (res['username'] as String?)?.trim() ?? '';
            if (fullName.isNotEmpty) {
              displayName = fullName;
            } else if (username.isNotEmpty) {
              displayName = username;
            }
          }

          userNameMap[c.otherUserId] = displayName;
        } catch (_) {
          userNameMap[c.otherUserId] = 'İsimsiz';
        }
      }

      // 4) VM enrich
      for (final c in convList) {
        c.rideTitle = rideTitleMap[c.rideId] ?? 'Yolculuk';
        c.otherName = userNameMap[c.otherUserId] ?? 'İsimsiz';
      }

      // 5) En yeni üstte
      convList.sort((a, b) => b.lastTime.compareTo(a.lastTime));

      // 6) Değişiklik yoksa setState yapmayalım (liste zıplamasın)
      final oldKey = _conversations.isNotEmpty ? _conversations.first.key : null;
      final newKey = convList.isNotEmpty ? convList.first.key : null;
      final oldUnread = _conversations.isNotEmpty ? _conversations.first.unreadCount : 0;
      final newUnread = convList.isNotEmpty ? convList.first.unreadCount : 0;

      if (!mounted) return;

      final shouldUpdate =
          _conversations.length != convList.length ||
          oldKey != newKey ||
          oldUnread != newUnread;

      if (shouldUpdate) {
        setState(() => _conversations = convList);
      }
    } catch (e) {
      if (!mounted) return;
      // showLoading değilse spam yapmayalım
      if (showLoading) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Mesajlar yüklenemedi: $e')),
        );
      }
    } finally {
      if (showLoading && mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openConversation(_ConversationVm c) async {
    try {
      final ride = await _rideSvc.getRideById(c.rideId);
      if (!mounted) return;

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatPage(
            ride: ride,
            receiverId: c.otherUserId,
          ),
        ),
      );

      // geri dönünce güncelle (rozet kaybolsun)
      await _loadConversations(showLoading: false);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sohbet açılamadı: $e')),
      );
    }
  }

  String _fmtTime(DateTime dt) {
    final d = dt.toLocal();
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final hasData = _conversations.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mesajlarım'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: () => _loadConversations(showLoading: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !hasData
              ? const Center(child: Text('Henüz hiç mesajın yok.'))
              : RefreshIndicator(
                  onRefresh: () => _loadConversations(showLoading: true),
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    itemCount: _conversations.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final c = _conversations[index];

                      final timeStr = _fmtTime(c.lastTime);
                      final titleWeight =
                          c.unreadCount > 0 ? FontWeight.w800 : FontWeight.w600;

                      final letter = c.otherName.isNotEmpty
                          ? c.otherName[0].toUpperCase()
                          : '?';

                      return Card(
                        elevation: 0.6,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => _openConversation(c),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: Row(
                              children: [
                                _AvatarWithBadge(
                                  letter: letter,
                                  unreadCount: c.unreadCount,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              c.otherName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(fontWeight: titleWeight),
                                            ),
                                          ),
                                          Text(
                                            timeStr,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey[600],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        c.rideTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[700],
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        c.lastText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.grey[800],
                                          fontWeight: c.unreadCount > 0
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(Icons.chevron_right),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

class _ConversationVm {
  final String rideId;
  final String otherUserId;

  String lastText;
  DateTime lastTime;

  // ✅ Default değerleri burada ver
  String rideTitle = 'Yolculuk';
  String otherName = 'İsimsiz';

  int unreadCount;

  _ConversationVm({
    required this.rideId,
    required this.otherUserId,
    required this.lastText,
    required this.lastTime,
    this.unreadCount = 0,
  });

  String get key => '$rideId|$otherUserId';
}



class _AvatarWithBadge extends StatelessWidget {
  final String letter;
  final int unreadCount;

  const _AvatarWithBadge({
    required this.letter,
    required this.unreadCount,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: 20,
          child: Text(
            letter,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        if (unreadCount > 0)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text(
                unreadCount > 99 ? '99+' : unreadCount.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
