class Ride {
  final String id;
  final String ownerId;
  final String fromCity;
  final String toCity;
  final DateTime date; // SADECE GÜN
  final int seats;
  final double price;
  final String? note;
  final bool isCityInside;
  final bool womenOnly;

  Ride({
    required this.id,
    required this.ownerId,
    required this.fromCity,
    required this.toCity,
    required this.date,
    required this.seats,
    required this.price,
    this.note,
    this.isCityInside = true,
    this.womenOnly = false,
  });

  static String _yyyyMmDd(DateTime d) => d.toIso8601String().split('T').first;

  Map<String, dynamic> toInsertMap() => {
        'owner_id': ownerId,
        'from_city': fromCity,
        'to_city': toCity,
        'date': _yyyyMmDd(date),
        'seats': seats,
        'price': price,
        'note': note,
        'is_city_inside': isCityInside,
        'women_only': womenOnly,
      };

  static int _toInt(dynamic v, {int fallback = 1}) {
    if (v == null) return fallback;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim()) ?? fallback;
    return int.tryParse(v.toString()) ?? fallback;
  }

  static double _toDouble(dynamic v, {double fallback = 0}) {
    if (v == null) return fallback;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    if (v is num) return v.toDouble();
    if (v is String) {
      final s = v.trim().replaceAll(',', '.');
      return double.tryParse(s) ?? fallback;
    }
    return double.tryParse(v.toString()) ?? fallback;
  }

  static bool _toBool(dynamic v, {bool fallback = false}) {
    if (v == null) return fallback;
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) {
      final s = v.trim().toLowerCase();
      if (s == 'true' || s == '1') return true;
      if (s == 'false' || s == '0') return false;
      return fallback;
    }
    return fallback;
  }

  static DateTime _toDate(dynamic v) {
    DateTime onlyDay(DateTime d) => DateTime(d.year, d.month, d.day);

    if (v == null) return onlyDay(DateTime.now());

    if (v is DateTime) return onlyDay(v);

    if (v is String) {
      final dt = DateTime.tryParse(v.trim());
      if (dt != null) return onlyDay(dt);
      return onlyDay(DateTime.now());
    }

    if (v is num) {
      final n = v.toInt();
      final ms = (n < 1000000000000) ? n * 1000 : n; // saniye gelirse ms’e çevir
      final dt = DateTime.fromMillisecondsSinceEpoch(ms);
      return onlyDay(dt);
    }

    return onlyDay(DateTime.now());
  }

  factory Ride.fromMap(Map<String, dynamic> m) {
    final s = _toInt(m['seats'], fallback: 1);
    return Ride(
      id: (m['id'] ?? '').toString(),
      ownerId: (m['owner_id'] ?? '').toString(),
      fromCity: (m['from_city'] ?? '').toString(),
      toCity: (m['to_city'] ?? '').toString(),
      date: _toDate(m['date']),
      seats: s < 1 ? 1 : s,
      price: _toDouble(m['price'], fallback: 0),
      note: (m['note'] == null) ? null : m['note'].toString(),
      isCityInside: _toBool(m['is_city_inside'], fallback: true),
      womenOnly: _toBool(m['women_only'], fallback: false),
    );
  }

  String get dateStr =>
      '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
}
