import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/message.dart';

class MessageService {
  final _c = Supabase.instance.client;

  String get _myId {
    final u = _c.auth.currentUser;
    if (u == null) throw Exception('Giriş gerekli');
    return u.id;
  }

  /// Belirli bir yolculukta (rideId),
  /// giriş yapmış kullanıcı ile otherUserId arasındaki konuşmayı getirir.
  Future<List<Message>> fetchConversation({
    required String rideId,
    required String otherUserId,
  }) async {
    final myId = _myId;

    final data = await _c
        .from('messages')
        .select('id, ride_id, sender_id, receiver_id, text, created_at, is_read, read_at')
        .eq('ride_id', rideId)
        .or(
          'and(sender_id.eq.$myId,receiver_id.eq.$otherUserId),'
          'and(sender_id.eq.$otherUserId,receiver_id.eq.$myId)',
        )
        .order('created_at', ascending: true);

    return (data as List)
        .map((e) => Message.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Yeni mesaj gönderir.
  Future<void> sendMessage({
    required String rideId,
    required String receiverId,
    required String text,
  }) async {
    final myId = _myId;

    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    await _c.from('messages').insert({
      'ride_id': rideId,
      'sender_id': myId,
      'receiver_id': receiverId,
      'text': trimmed,
      // is_read default false
    });
  }

  /// Mevcut kullanıcının dahil olduğu TÜM mesaj kayıtlarını getirir.
  /// (MyMessagesPage gruplama için kullanılıyor)
  Future<List<Message>> fetchAllMyMessages() async {
    final myId = _myId;

    final data = await _c
        .from('messages')
        .select('id, ride_id, sender_id, receiver_id, text, created_at, is_read, read_at')
        .or('sender_id.eq.$myId,receiver_id.eq.$myId')
        .order('created_at', ascending: false);

    return (data as List)
        .map((e) => Message.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// ✅ Rozet için: Bu konuşmada (rideId + otherUserId) bana gelen okunmamış mesaj sayısı
  Future<int> getUnreadCount({
  required String rideId,
  required String otherUserId,
}) async {
  final currentUser = _c.auth.currentUser;
  if (currentUser == null) throw Exception('Giriş gerekli');

  final myId = currentUser.id;

  final data = await _c
      .from('messages')
      .select('id')
      .eq('ride_id', rideId)
      .eq('receiver_id', myId)
      .eq('sender_id', otherUserId)
      .eq('is_read', false);

  return (data as List).length;
}


  /// Bir konuşmadaki (rideId + otherUser) bana gelen tüm mesajları okundu yap.
  Future<void> markConversationAsRead({
    required String rideId,
    required String otherUserId,
  }) async {
    final myId = _myId;

    await _c
        .from('messages')
        .update({
          'is_read': true,
          'read_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('ride_id', rideId)
        .eq('receiver_id', myId)
        .eq('sender_id', otherUserId)
        .eq('is_read', false);
  }
}
