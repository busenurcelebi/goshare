class Message {
  final String id;
  final String rideId;
  final String senderId;
  final String receiverId;
  final String text;
  final DateTime createdAt;
  

  /// Okundu mu?
  final bool isRead;

  /// Okunduysa zamanı (opsiyonel – ileride rozet/log için)
  final DateTime? readAt;

  Message({
    required this.id,
    required this.rideId,
    required this.senderId,
    required this.receiverId,
    required this.text,
    required this.createdAt,
    this.isRead = false,
    this.readAt,
  });

  factory Message.fromMap(Map<String, dynamic> m) {
    return Message(
      id: m['id'] as String,
      rideId: m['ride_id'] as String,
      senderId: m['sender_id'] as String,
      receiverId: m['receiver_id'] as String,
      text: (m['text'] as String?) ?? '',
      createdAt: DateTime.parse(m['created_at'] as String),
      isRead: (m['is_read'] as bool?) ?? false,
      readAt: m['read_at'] == null
          ? null
          : DateTime.parse(m['read_at'] as String),
    );
  }

  /// Mesaj gönderirken kullanılacak map
  Map<String, dynamic> toInsertMap() {
    return {
      'ride_id': rideId,
      'sender_id': senderId,
      'receiver_id': receiverId,
      'text': text,
      // is_read ve read_at Supabase default / update ile yönetilir
    };
  }
}
