import 'dart:convert';
import 'package:http/http.dart' as http;

class ProvinceVm {
  final int id;
  final String name;
  ProvinceVm({required this.id, required this.name});
}

class DistrictVm {
  final int id;
  final String name;
  DistrictVm({required this.id, required this.name});
}

class TurkeyGeoService {
  static const _base = 'https://api.turkiyeapi.dev';

  List<ProvinceVm>? _provinceCache;
  final Map<String, List<DistrictVm>> _districtCacheByProvinceName = {};

  Future<List<ProvinceVm>> getProvinces() async {
    if (_provinceCache != null) return _provinceCache!;
    final uri = Uri.parse('$_base/v1/provinces?fields=id,name&limit=1000');
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('İller yüklenemedi (HTTP ${res.statusCode}).');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final data = (body['data'] as List).cast<Map<String, dynamic>>();
    final list = data
        .map((m) => ProvinceVm(id: m['id'] as int, name: m['name'] as String))
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    _provinceCache = list;
    return list;
  }

  Future<List<DistrictVm>> getDistrictsByProvinceName(String provinceName) async {
    if (_districtCacheByProvinceName.containsKey(provinceName)) {
      return _districtCacheByProvinceName[provinceName]!;
    }

    // province parametresi ile filtre (dokümantasyonda var)
    final uri = Uri.parse(
      '$_base/v1/districts?fields=id,name&province=${Uri.encodeComponent(provinceName)}&limit=2000',
    );
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('İlçeler yüklenemedi (HTTP ${res.statusCode}).');
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final data = (body['data'] as List).cast<Map<String, dynamic>>();
    final list = data
        .map((m) => DistrictVm(id: m['id'] as int, name: m['name'] as String))
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    _districtCacheByProvinceName[provinceName] = list;
    return list;
  }
}
