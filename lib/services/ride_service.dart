import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:postgrest/postgrest.dart';

import '../models/ride.dart';

class RideService {
  final _c = Supabase.instance.client;

  // Bugün veya gelecek mi kontrolü (sadece gün bazında)
  bool _isTodayOrFuture(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final rideDay = DateTime(d.year, d.month, d.day);
    return !rideDay.isBefore(today); // bugün veya sonrası
  }

  /// Postgres/Postgrest hatalarını kullanıcı dostu mesaja çevir
  String _friendlyDbError(PostgrestException e) {
    // Not: e.code her zaman dolu olmayabilir; message'a da bakıyoruz.
    final code = (e.code ?? '').trim();
    final msg = (e.message).toLowerCase();

    // Unique violation (ör. already joined)
    if (code == '23505') {
      return 'Bu işlem daha önce yapılmış görünüyor.';
    }

    // Foreign key violation
    if (code == '23503') {
      return 'İlgili kayıt bulunamadı. Lütfen sayfayı yenileyip tekrar deneyin.';
    }

    // RLS / yetki
    if (code == '42501' ||
        msg.contains('row level security') ||
        msg.contains('permission')) {
      return 'Bu işlem için yetkiniz yok. Lütfen giriş yapıp tekrar deneyin.';
    }

    // Network / bağlantı (Supabase bazen farklı mesajlar döndürebiliyor)
    if (msg.contains('failed host lookup') ||
        msg.contains('socket') ||
        msg.contains('timeout') ||
        msg.contains('network')) {
      return 'İnternet bağlantısı nedeniyle işlem tamamlanamadı. Lütfen tekrar deneyin.';
    }

    return 'İşlem sırasında bir hata oluştu. Lütfen tekrar deneyin.';
  }

  // ---------------------------
  // CRUD + Listeleme
  // ---------------------------

  Future<void> createRide({
    required String fromCity,
    required String toCity,
    required DateTime date, // SADECE GÜN kullanılacak
    required int seats,
    required double price,
    String? note,
    bool isCityInside = true,
    bool womenOnly = false, // 🔒 Kadınlara özel parametre
  }) async {
    final uid = _c.auth.currentUser?.id;
    if (uid == null) throw Exception('Devam etmek için giriş yapmalısınız.');

    final dateStr = date.toIso8601String().split('T').first; // YYYY-MM-DD

    try {
      await _c.from('rides').insert({
        'owner_id': uid,
        'from_city': fromCity,
        'to_city': toCity,
        'date': dateStr,
        'seats': seats,
        'price': price,
        'note': (note?.trim().isEmpty ?? true) ? null : note!.trim(),
        'is_city_inside': isCityInside,
        'women_only': womenOnly, // 🔒 Supabase kolonu
      });
    } on PostgrestException catch (e) {
      throw Exception(_friendlyDbError(e));
    }
  }

  /// Genel liste (geçmiş ilanlar filtrelenir)
  Future<List<Ride>> listRides({int limit = 50}) async {
    try {
      final data = await _c
          .from('rides')
          .select()
          .order('date', ascending: true)
          .limit(limit);

      final all = (data as List)
          .map((e) => Ride.fromMap(Map<String, dynamic>.from(e)))
          .toList();

      // 🔴 Geçmiş tarihli ilanları gösterme
      return all.where((r) => _isTodayOrFuture(r.date)).toList();
    } on PostgrestException catch (e) {
      throw Exception(_friendlyDbError(e));
    }
  }

  /// Sadece giriş yapan kullanıcının ilanları (geçmişler gizlenir)
  Future<List<Ride>> myRides() async {
    final uid = _c.auth.currentUser?.id;
    if (uid == null) throw Exception('Devam etmek için giriş yapmalısınız.');

    try {
      final data = await _c
          .from('rides')
          .select()
          .eq('owner_id', uid)
          .order('date', ascending: false);

      final all = (data as List)
          .map((e) => Ride.fromMap(Map<String, dynamic>.from(e)))
          .toList();

      return all.where((r) => _isTodayOrFuture(r.date)).toList();
    } on PostgrestException catch (e) {
      throw Exception(_friendlyDbError(e));
    }
  }

 
/// ✅ Kullanıcının katıldığı yolculuklar (IN/JOIN yok, tek tek getirir)
Future<List<Ride>> myJoinedRides({int limit = 10}) async {
  final uid = _c.auth.currentUser?.id;
  if (uid == null) throw Exception('Devam etmek için giriş yapmalısınız.');

  try {
    final rp = await _c
        .from('ride_participants')
        .select('ride_id')
        .eq('user_id', uid)
        .limit(limit);

    final ids = (rp as List)
        .map((e) => (e as Map<String, dynamic>)['ride_id'] as String?)
        .whereType<String>()
        .toList();

    if (ids.isEmpty) return [];

    final rides = <Ride>[];

    for (final id in ids) {
      final row = await _c.from('rides').select().eq('id', id).maybeSingle();
      if (row != null) {
        rides.add(Ride.fromMap(Map<String, dynamic>.from(row)));
      }
    }

    rides.sort((a, b) => a.date.compareTo(b.date));

    final filtered = rides.where((r) => _isTodayOrFuture(r.date)).toList();
    return filtered.take(limit).toList();
  } on PostgrestException catch (e) {
    throw Exception(_friendlyDbError(e));
  }
}



  Future<List<Ride>> listWithFilters({
    bool? cityInside, // geriye uyumluluk (kullanılmıyor)
    DateTime? date, // sadece gün
    int? minSeats,
    double? minPrice,
    double? maxPrice,
    String? fromCity,
    String? toCity,
    int limit = 200,
  }) async {
    try {
      var q = _c.from('rides').select();

      if (date != null) {
        final day = date.toIso8601String().split('T').first; // YYYY-MM-DD
        q = q.eq('date', day);
      }

      if (minSeats != null) {
        q = q.gte('seats', minSeats);
      }

      if (minPrice != null) {
        q = q.gte('price', minPrice);
      }

      if (maxPrice != null) {
        q = q.lte('price', maxPrice);
      }

      final data = await q.order('date', ascending: true).limit(limit);

      final all = (data as List)
          .map((e) => Ride.fromMap(Map<String, dynamic>.from(e)))
          .toList();

      // Geçmiş ilanları gösterme
      return all.where((r) => _isTodayOrFuture(r.date)).toList();
    } on PostgrestException catch (e) {
      throw Exception(_friendlyDbError(e));
    }
  }

  Future<Ride> getRideById(String id) async {
    try {
      final data = await _c.from('rides').select().eq('id', id).maybeSingle();
      if (data == null) throw Exception('İlan bulunamadı.');
      return Ride.fromMap(Map<String, dynamic>.from(data));
    } on PostgrestException catch (e) {
      throw Exception(_friendlyDbError(e));
    }
  }

  Future<void> updateRide(
    String id, {
    String? fromCity,
    String? toCity,
    DateTime? date, // SADECE GÜN
    int? seats,
    double? price,
    String? note,
    bool? isCityInside,
    bool? womenOnly, // 🔒 kadınlara özel güncellenebilir
  }) async {
    final map = <String, dynamic>{};
    if (fromCity != null) map['from_city'] = fromCity.trim();
    if (toCity != null) map['to_city'] = toCity.trim();
    if (date != null) map['date'] = date.toIso8601String().split('T').first;
    if (seats != null) map['seats'] = seats;
    if (price != null) map['price'] = price;
    if (note != null) map['note'] = note.trim().isEmpty ? null : note.trim();
    if (isCityInside != null) map['is_city_inside'] = isCityInside;
    if (womenOnly != null) map['women_only'] = womenOnly;
    if (map.isEmpty) return;

    try {
      await _c.from('rides').update(map).eq('id', id);
    } on PostgrestException catch (e) {
      throw Exception(_friendlyDbError(e));
    }
  }

  Future<void> deleteRide(String id) async {
    try {
      await _c.from('rides').delete().eq('id', id);
    } on PostgrestException catch (e) {
      throw Exception(_friendlyDbError(e));
    }
  }

  // ---------------------------
  // Rezervasyon / Katılım
  // ---------------------------

  /// Kullanıcıyı belirtilen yolculuğa katılır.
  /// Eğer ilan women_only ise ve kullanıcının gender'ı 'female' değilse hata fırlatır.
  ///
  /// ✅ İdempotent: kullanıcı zaten katılmışsa (23505) hata vermeden "başarılı" sayar.
  Future<void> joinRide(String rideId) async {
    final user = _c.auth.currentUser;
    if (user == null) throw Exception('Devam etmek için giriş yapmalısınız.');

    // (Opsiyonel) UI hızlı geri bildirim için women_only kontrolünü burada tutabiliriz
    try {
      final rideRaw = await _c
          .from('rides')
          .select('women_only')
          .eq('id', rideId)
          .maybeSingle();

      if (rideRaw == null) {
        throw Exception('İlan bulunamadı.');
      }

      final womenOnly = (rideRaw['women_only'] as bool?) ?? false;
      if (womenOnly) {
        final gender = (user.userMetadata?['gender'] as String?)?.toLowerCase();
        if (gender != 'female') {
          throw Exception('Bu ilan yalnızca kadın yolcular içindir.');
        }
      }

      // ✅ Kesin koltuk kontrolü + join işlemi artık server-side
      await _c.rpc('join_ride', params: {'p_ride_id': rideId});
    } on PostgrestException catch (e) {
      // RPC tarafında raise exception -> genelde code: P0001 gelir
      final msgLower = e.message.toLowerCase();

      if (e.code == '23505') return; // zaten katıldı -> sessizce geç

      if (e.code == 'P0001' ||
          msgLower.contains('yolculuk dolu') ||
          msgLower.contains('boş koltuk')) {
        throw Exception('Bu yolculuk dolu. Boş koltuk kalmadı.');
      }

      throw Exception(_friendlyDbError(e));
    }
  }

  /// Kullanıcıyı belirtilen yolculuktan çıkarır.
  Future<void> leaveRide(String rideId) async {
    final uid = _c.auth.currentUser?.id;
    if (uid == null) throw Exception('Devam etmek için giriş yapmalısınız.');

    try {
      await _c
          .from('ride_participants')
          .delete()
          .match({'ride_id': rideId, 'user_id': uid});
    } on PostgrestException catch (e) {
      throw Exception(_friendlyDbError(e));
    }
  }

  /// İlan için toplam katılımcı sayısını döndürür.
  Future<int> getParticipantCount(String rideId) async {
    try {
      final data =
          await _c.from('ride_participants').select().eq('ride_id', rideId);

      return (data as List).length;
    } on PostgrestException catch (e) {
      throw Exception(_friendlyDbError(e));
    }
  }

  /// Giriş yapan kullanıcı bu ilana katılmış mı?
  Future<bool> hasJoined(String rideId) async {
    final uid = _c.auth.currentUser?.id;
    if (uid == null) return false;

    try {
      final res = await _c
          .from('ride_participants')
          .select()
          .eq('ride_id', rideId)
          .eq('user_id', uid)
          .maybeSingle();

      return res != null;
    } on PostgrestException {
      return false;
    }
  }

  // ---------------------------
  // Realtime (opsiyonel)
  // ---------------------------

  RealtimeChannel subscribeNewRides(void Function(Ride) onInsert) {
    final channel = _c
        .channel('public:rides')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'rides',
          callback: (payload) {
            final rec = Map<String, dynamic>.from(payload.newRecord);
            onInsert(Ride.fromMap(rec));
          },
        )
        .subscribe();
    return channel;
  }

  Future<void> unsubscribe(RealtimeChannel channel) async {
    await _c.removeChannel(channel);
  }

  Future<int> countRidesByOwner(String ownerId) async {
    try {
      final data = await _c.from('rides').select('id').eq('owner_id', ownerId);
      return (data as List).length;
    } on PostgrestException catch (e) {
      throw Exception(_friendlyDbError(e));
    }
  }
}
