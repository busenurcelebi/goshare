import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

class ProvinceVm {
  final String name;
  final List<String> districts;

  ProvinceVm({required this.name, required this.districts});
}

class LocationService {
  LocationService._();
  static final LocationService instance = LocationService._();

  bool _loaded = false;
  List<ProvinceVm> _provinces = [];

  Future<void> ensureLoaded() async {
    if (_loaded) return;

    final jsonStr =
        await rootBundle.loadString('assets/locations/tr_provinces_districts.json');

    final Map<String, dynamic> root = jsonDecode(jsonStr) as Map<String, dynamic>;
    final List<dynamic> raw = (root['provinces'] as List<dynamic>? ?? []);

    final provinces = <ProvinceVm>[];
    for (final p in raw) {
      final mp = Map<String, dynamic>.from(p as Map);
      final name = (mp['name'] ?? '').toString().trim();
      final districtsRaw = (mp['districts'] as List<dynamic>? ?? []);
      final districts = districtsRaw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
      if (name.isEmpty) continue;

      provinces.add(ProvinceVm(name: name, districts: districts));
    }

    // İstersen alfabetik sıralayalım
    provinces.sort((a, b) => a.name.compareTo(b.name));

    _provinces = provinces;
    _loaded = true;
  }

  List<String> provinceNames() =>
      _provinces.map((e) => e.name).toList(growable: false);

  List<String> districtsOf(String? provinceName) {
    final p = (provinceName ?? '').trim();
    if (p.isEmpty) return const [];
    final found = _provinces.where((x) => x.name == p).toList();
    if (found.isEmpty) return const [];
    return found.first.districts;
  }

  bool hasProvince(String? name) {
    final n = (name ?? '').trim();
    if (n.isEmpty) return false;
    return _provinces.any((p) => p.name == n);
  }

  bool hasDistrict(String? province, String? district) {
    final d = (district ?? '').trim();
    if (d.isEmpty) return false;
    return districtsOf(province).contains(d);
  }
}
