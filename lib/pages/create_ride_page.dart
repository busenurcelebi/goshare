import 'package:flutter/material.dart';
import '../services/ride_service.dart';
import '../services/location_service.dart';


class CreateRidePage extends StatefulWidget {
  const CreateRidePage({super.key});

  @override
  State<CreateRidePage> createState() => _CreateRidePageState();
}

class _CreateRidePageState extends State<CreateRidePage> {
  int? _asInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim());
  return int.tryParse(v.toString());
}

  final _formKey = GlobalKey<FormState>();
  final _svc = RideService();
 

  final _fromCtrl = TextEditingController(); // preview + sheet için KORUNDU
  final _toCtrl = TextEditingController(); // preview + sheet için KORUNDU
  final _seatsCtrl = TextEditingController(text: '1');
  final _priceCtrl = TextEditingController(text: '0');
  final _noteCtrl = TextEditingController();

  final _seatsFocus = FocusNode();
  final _priceFocus = FocusNode();
  final _noteFocus = FocusNode();

  DateTime? _date;
  bool _saving = false;

  /// 🔒 Kadınlara özel / güvenli mod seçeneği
  bool _womenOnly = false;

  // ✅ İl/İlçe state
  List<Map<String, dynamic>> _cities = [];
  List<Map<String, dynamic>> _fromDistricts = [];
  List<Map<String, dynamic>> _toDistricts = [];

  String? _fromCityName;
  int? _fromCityId;
  String? _fromDistrictName;

  String? _toCityName;
  int? _toCityId;
  String? _toDistrictName;

  bool _loadingCities = true;
  bool _loadingFromDistricts = false;
  bool _loadingToDistricts = false;

  @override
  void initState() {
    super.initState();
    _loadCities();
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    _seatsCtrl.dispose();
    _priceCtrl.dispose();
    _noteCtrl.dispose();

    _seatsFocus.dispose();
    _priceFocus.dispose();
    _noteFocus.dispose();

    super.dispose();
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _loadCities() async {
  setState(() => _loadingCities = true);

  try {
    await LocationService.instance.ensureLoaded();

    final names = LocationService.instance
        .provinceNames()
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    // ✅ Mevcut kodun bozulmaması için id üretiyoruz (1..n)
    final list = <Map<String, dynamic>>[];
    for (var i = 0; i < names.length; i++) {
      list.add({'id': i + 1, 'name': names[i]});
    }

    if (!mounted) return;

    setState(() {
      _cities = list;

      // seçili id artık yoksa temizle
      final ids = _cities.map((c) => c['id'] as int).toSet();
      if (_fromCityId != null && !ids.contains(_fromCityId)) {
        _fromCityId = null;
        _fromCityName = null;
        _fromDistrictName = null;
        _fromDistricts = [];
      }
      if (_toCityId != null && !ids.contains(_toCityId)) {
        _toCityId = null;
        _toCityName = null;
        _toDistrictName = null;
        _toDistricts = [];
      }
    });
  } catch (e) {
    debugPrint('loadCities(asset) error: $e');
    if (!mounted) return;
    _toast('Şehirler yüklenemedi (asset). pubspec ve dosya yolunu kontrol et.');
  } finally {
    if (mounted) setState(() => _loadingCities = false);
  }
}



  Future<void> _loadDistricts({required int cityId, required bool isFrom}) async {
  if (isFrom) {
    setState(() {
      _loadingFromDistricts = true;
      _fromDistricts = [];
      _fromDistrictName = null;
    });
  } else {
    setState(() {
      _loadingToDistricts = true;
      _toDistricts = [];
      _toDistrictName = null;
    });
  }

  try {
    await LocationService.instance.ensureLoaded();

    // cityId -> cityName
    final row = _cities.firstWhere(
      (x) => _asInt(x['id']) == cityId,
      orElse: () => <String, dynamic>{},
    );
    final cityName = (row['name'] ?? '').toString().trim();
    if (cityName.isEmpty) return;

    final districts = LocationService.instance
        .districtsOf(cityName)
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    // ✅ mevcut UI kodun bozulmasın diye id üretiyoruz
    final list = <Map<String, dynamic>>[];
    for (var i = 0; i < districts.length; i++) {
      list.add({'id': i + 1, 'name': districts[i]});
    }

    if (!mounted) return;
    setState(() {
      if (isFrom) {
        _fromDistricts = list;
      } else {
        _toDistricts = list;
      }
    });
  } catch (e) {
    debugPrint('loadDistricts(asset) error: $e');
    if (!mounted) return;
    _toast('İlçeler yüklenemedi (asset).');
  } finally {
    if (!mounted) return;
    setState(() {
      if (isFrom) {
        _loadingFromDistricts = false;
      } else {
        _loadingToDistricts = false;
      }
    });
  }
}


  String _fmtDate(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd.$mm.${d.year}';
  }

  int _parseSeats() => int.tryParse(_seatsCtrl.text.trim()) ?? 1;
  double _parsePrice() => double.tryParse(_priceCtrl.text.trim()) ?? 0;

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  DateTime _nextWeekend() {
    final now = DateTime.now();
    var d = DateTime(now.year, now.month, now.day);
    while (d.weekday != DateTime.saturday) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) {
      if (!mounted) return;
      setState(() => _date = DateTime(picked.year, picked.month, picked.day));
    }
  }

  bool _validateDate() {
    if (_date != null) return true;
    _toast('Lütfen tarih seç.');
    return false;
  }

  String _routeLabel(String? city, String? district) {
    if (city == null || city.trim().isEmpty) return '';
    if (district == null || district.trim().isEmpty) return city.trim();
    return '${city.trim()} / ${district.trim()}';
  }

  void _syncRouteControllers() {
    _fromCtrl.text = _routeLabel(_fromCityName, _fromDistrictName);
    _toCtrl.text = _routeLabel(_toCityName, _toDistrictName);
  }

  Future<void> _submit() async {
    final okForm = _formKey.currentState?.validate() ?? false;
    if (!okForm) return;
    if (!_validateDate()) return;

    // İl zorunlu (ilçe opsiyonel)
    if (_fromCityName == null || _toCityName == null) {
      _toast('Lütfen kalkış ve varış ilini seç.');
      return;
    }

    // ✅ KRİTİK: DB’ye il+ilçe label’ı yaz
    final fromLabel = _routeLabel(_fromCityName, _fromDistrictName);
    final toLabel = _routeLabel(_toCityName, _toDistrictName);

    setState(() => _saving = true);

    try {
      await _svc.createRide(
        fromCity: fromLabel,
        toCity: toLabel,
        date: _date!,
        seats: _parseSeats(),
        price: _parsePrice(),
        note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
        womenOnly: _womenOnly,
      );

      if (!mounted) return;

      _syncRouteControllers();

      await _showCreatedSheet(
        from: _fromCtrl.text.trim(),
        to: _toCtrl.text.trim(),
        dateText: _fmtDate(_date!),
        seats: _parseSeats(),
        price: _parsePrice(),
        womenOnly: _womenOnly,
      );
    } catch (e) {
      debugPrint('createRide error: $e');
      if (!mounted) return;
      _toast('İlan oluşturulamadı. Lütfen tekrar dene.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showCreatedSheet({
    required String from,
    required String to,
    required String dateText,
    required int seats,
    required double price,
    required bool womenOnly,
  }) async {
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: cs.primary.withAlpha(22),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.check_circle, color: cs.primary),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'İlan yayınlandı',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFF000000).withAlpha(18),
                    ),
                    color: Colors.white,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$from → $to',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _sheetPill(Icons.calendar_today, dateText),
                          _sheetPill(Icons.event_seat, '$seats koltuk'),
                          _sheetPill(Icons.payments, '₺${price.toStringAsFixed(0)}'),
                          if (womenOnly) _sheetPill(Icons.verified_user, 'Kadınlara özel'),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.pop(context);
                        },
                        icon: const Icon(Icons.home_outlined),
                        label: const Text('Ana sayfa'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.pop(context);
                          Navigator.pushNamed(context, '/my-rides');
                        },
                        icon: const Icon(Icons.directions_car),
                        label: const Text('Benim ilanlarım'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _sheetPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: Colors.white,
        border: Border.all(color: const Color(0xFF000000).withAlpha(18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, {String? subtitle, IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required List<Widget> children}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      ),
    );
  }

  Widget _dd({
    required String label,
    required String? value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
    String? Function(String?)? validator,
    IconData? prefixIcon,
    String? hint,
    bool enabled = true,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      items: items,
      onChanged: enabled ? onChanged : null,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: prefixIcon == null ? null : Icon(prefixIcon),
        hintText: hint,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final selectedDate = _date;

    final cityItems = _cities
        .map((c) => DropdownMenuItem<String>(
              value: c['id'].toString(),
              child: Text((c['name'] as String).trim()),
            ))
        .toList();

    final fromDistrictItems = _fromDistricts
        .map((d) => DropdownMenuItem<String>(
              value: d['id'].toString(),
              child: Text((d['name'] as String).trim()),
            ))
        .toList();

    final toDistrictItems = _toDistricts
        .map((d) => DropdownMenuItem<String>(
              value: d['id'].toString(),
              child: Text((d['name'] as String).trim()),
            ))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('İlan Oluştur'),
        actions: [
          IconButton(
            tooltip: 'Kaydet',
            onPressed: _saving ? null : _submit,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [cs.primary.withAlpha(26), Colors.white],
                  ),
                  border: Border.all(color: const Color(0xFF000000).withAlpha(18)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: cs.primary.withAlpha(30),
                      child: Icon(Icons.add_road, color: cs.primary),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Rota, tarih ve fiyat bilgilerini gir. İlanın yayınlandıktan sonra listelerde görünecek.',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              _card(
                children: [
                  _sectionTitle(
                    'Rota',
                    subtitle: 'Kalkış ve varışı seç. İlçe seçimi opsiyonel.',
                    icon: Icons.route,
                  ),
                  if (_loadingCities)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: LinearProgressIndicator(minHeight: 3),
                    ),

                  _dd(
                    label: 'Nereden (İl)',
                    value: _fromCityId?.toString(),
                    items: cityItems,
                    enabled: !_loadingCities && _cities.isNotEmpty,
                    prefixIcon: Icons.my_location,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Zorunlu' : null,
                    onChanged: (v) async {
                      if (v == null) return;
                      final id = int.tryParse(v);
                      if (id == null) return;

                      final name =
                          _cities.firstWhere((x) => x['id'].toString() == v)['name'].toString();

                      setState(() {
                        _fromCityId = id;
                        _fromCityName = name;
                        _fromDistrictName = null;
                        _fromDistricts = [];
                      });
                      _syncRouteControllers();
                      await _loadDistricts(cityId: id, isFrom: true);
                    },
                  ),
                  const SizedBox(height: 12),

                  _dd(
                    label: 'Nereden (İlçe) (opsiyonel)',
                    value: _fromDistrictName == null
                        ? null
                        : _fromDistricts
                            .firstWhere(
                              (x) => x['name'].toString() == _fromDistrictName,
                              orElse: () => {},
                            )['id']
                            ?.toString(),
                    items: fromDistrictItems,
                    enabled: _fromCityId != null && !_loadingFromDistricts,
                    prefixIcon: Icons.location_city,
                    hint: _fromCityId == null ? 'Önce il seç' : null,
                    onChanged: (v) {
                      if (v == null) {
                        setState(() => _fromDistrictName = null);
                        _syncRouteControllers();
                        return;
                      }
                      final name =
                          _fromDistricts.firstWhere((x) => x['id'].toString() == v)['name'].toString();
                      setState(() => _fromDistrictName = name);
                      _syncRouteControllers();
                    },
                  ),
                  const SizedBox(height: 12),

                  _dd(
                    label: 'Nereye (İl)',
                    value: _toCityId?.toString(),
                    items: cityItems,
                    enabled: !_loadingCities && _cities.isNotEmpty,
                    prefixIcon: Icons.location_on,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Zorunlu' : null,
                    onChanged: (v) async {
                      if (v == null) return;
                      final id = int.tryParse(v);
                      if (id == null) return;

                      final name =
                          _cities.firstWhere((x) => x['id'].toString() == v)['name'].toString();

                      setState(() {
                        _toCityId = id;
                        _toCityName = name;
                        _toDistrictName = null;
                        _toDistricts = [];
                      });
                      _syncRouteControllers();
                      await _loadDistricts(cityId: id, isFrom: false);
                    },
                  ),
                  const SizedBox(height: 12),

                  _dd(
                    label: 'Nereye (İlçe) (opsiyonel)',
                    value: _toDistrictName == null
                        ? null
                        : _toDistricts
                            .firstWhere(
                              (x) => x['name'].toString() == _toDistrictName,
                              orElse: () => {},
                            )['id']
                            ?.toString(),
                    items: toDistrictItems,
                    enabled: _toCityId != null && !_loadingToDistricts,
                    prefixIcon: Icons.location_city,
                    hint: _toCityId == null ? 'Önce il seç' : null,
                    onChanged: (v) {
                      if (v == null) {
                        setState(() => _toDistrictName = null);
                        _syncRouteControllers();
                        return;
                      }
                      final name =
                          _toDistricts.firstWhere((x) => x['id'].toString() == v)['name'].toString();
                      setState(() => _toDistrictName = name);
                      _syncRouteControllers();
                    },
                  ),
                ],
              ),

              const SizedBox(height: 12),

              _card(
                children: [
                  _sectionTitle('Detaylar', subtitle: 'Koltuk sayısı, fiyat ve tarih seçimi.', icon: Icons.tune),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _seatsCtrl,
                          focusNode: _seatsFocus,
                          textInputAction: TextInputAction.next,
                          onFieldSubmitted: (_) => _priceFocus.requestFocus(),
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Koltuk',
                            prefixIcon: Icon(Icons.event_seat),
                          ),
                          validator: (v) {
                            final n = int.tryParse((v ?? '').trim());
                            if (n == null) return 'Sayı gir';
                            if (n <= 0) return '1 ve üzeri';
                            if (n > 8) return 'En fazla 8';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _priceCtrl,
                          focusNode: _priceFocus,
                          textInputAction: TextInputAction.next,
                          onFieldSubmitted: (_) => _noteFocus.requestFocus(),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Fiyat (₺)',
                            prefixIcon: Icon(Icons.payments),
                          ),
                          validator: (v) {
                            final n = double.tryParse((v ?? '').trim());
                            if (n == null) return 'Sayı gir';
                            if (n < 0) return '0 ve üzeri';
                            if (n > 999999) return 'Çok yüksek';
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: _pickDate,
                    child: Ink(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF000000).withAlpha(18)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today, color: cs.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              selectedDate == null ? 'Tarih seç' : _fmtDate(selectedDate),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: selectedDate == null ? Colors.grey[600] : const Color(0xFF111827),
                              ),
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _QuickDateChip(
                        label: 'Bugün',
                        selected: selectedDate != null && _isSameDay(selectedDate, DateTime.now()),
                        onTap: () {
                          final now = DateTime.now();
                          setState(() => _date = DateTime(now.year, now.month, now.day));
                        },
                      ),
                      _QuickDateChip(
                        label: 'Yarın',
                        selected: selectedDate != null &&
                            _isSameDay(selectedDate, DateTime.now().add(const Duration(days: 1))),
                        onTap: () {
                          final d = DateTime.now().add(const Duration(days: 1));
                          setState(() => _date = DateTime(d.year, d.month, d.day));
                        },
                      ),
                      _QuickDateChip(
                        label: 'Hafta sonu',
                        selected: false,
                        onTap: () {
                          final d = _nextWeekend();
                          setState(() => _date = DateTime(d.year, d.month, d.day));
                        },
                      ),
                      if (selectedDate != null)
                        _QuickDateChip(
                          label: 'Temizle',
                          selected: false,
                          isDestructive: true,
                          onTap: () => setState(() => _date = null),
                        ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 12),

              _card(
                children: [
                  _sectionTitle('Ek Bilgi', subtitle: 'Yolcular için kısa bir not bırakabilirsin.', icon: Icons.notes),
                  TextFormField(
                    controller: _noteCtrl,
                    focusNode: _noteFocus,
                    maxLines: 4,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Not (opsiyonel)',
                      prefixIcon: Icon(Icons.info_outline),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: cs.primary.withAlpha(10),
                      border: Border.all(color: cs.primary.withAlpha(30)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Switch(
                          value: _womenOnly,
                          onChanged: (v) => setState(() => _womenOnly = v),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Yalnızca kadın yolcu kabul ediyorum', style: TextStyle(fontWeight: FontWeight.w900)),
                              SizedBox(height: 4),
                              Text('Bu seçenek açıksa ilan sadece kadın yolculara önerilir.', style: TextStyle(fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              _card(
                children: [
                  _sectionTitle('Ön İzleme', subtitle: 'İlanın listede aşağı yukarı böyle görünecek.', icon: Icons.visibility),
                  _PreviewTile(
                    from: _fromCtrl.text.trim().isEmpty ? 'Nereden' : _fromCtrl.text.trim(),
                    to: _toCtrl.text.trim().isEmpty ? 'Nereye' : _toCtrl.text.trim(),
                    date: selectedDate == null ? 'Tarih' : _fmtDate(selectedDate),
                    seats: _parseSeats(),
                    price: _parsePrice(),
                    womenOnly: _womenOnly,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: const Color(0xFF000000).withAlpha(18))),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                  label: const Text('Vazgeç'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: _saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.check),
                  label: Text(_saving ? 'Kaydediliyor...' : 'Yayınla'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickDateChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool isDestructive;

  const _QuickDateChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final bg = selected ? cs.primary.withAlpha(22) : (isDestructive ? Colors.red.withAlpha(16) : Colors.white);
    final border = selected
        ? cs.primary.withAlpha(70)
        : (isDestructive ? Colors.red.withAlpha(60) : const Color(0xFF000000).withAlpha(18));
    final fg = isDestructive ? Colors.red : const Color(0xFF111827);

    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: bg,
          border: Border.all(color: border),
        ),
        child: Text(
          label,
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: fg),
        ),
      ),
    );
  }
}

class _PreviewTile extends StatelessWidget {
  final String from;
  final String to;
  final String date;
  final int seats;
  final double price;
  final bool womenOnly;

  const _PreviewTile({
    required this.from,
    required this.to,
    required this.date,
    required this.seats,
    required this.price,
    required this.womenOnly,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final priceText = '₺${price.toStringAsFixed(0)}';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white,
        border: Border.all(color: const Color(0xFF000000).withAlpha(18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: cs.primary.withAlpha(18),
                ),
                child: Row(
                  children: [
                    Icon(Icons.calendar_today, size: 16, color: cs.primary),
                    const SizedBox(width: 6),
                    Text(date, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                  ],
                ),
              ),
              const Spacer(),
              Text(priceText, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.my_location, size: 18, color: cs.primary),
              const SizedBox(width: 6),
              Expanded(child: Text(from, style: const TextStyle(fontWeight: FontWeight.w900))),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.location_on, size: 18, color: cs.primary),
              const SizedBox(width: 6),
              Expanded(child: Text(to, style: const TextStyle(fontWeight: FontWeight.w900))),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _pill(Icons.event_seat, '$seats koltuk'),
              if (womenOnly) _pill(Icons.verified_user, 'Kadınlara özel'),
            ],
          ),
        ],
      ),
    );
  }

  static Widget _pill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: Colors.white,
        border: Border.all(color: const Color(0xFF000000).withAlpha(18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
        ],
      ),
    );
  }
}
