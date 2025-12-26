import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ride.dart';
import '../services/ride_service.dart';
import '../services/location_service.dart';

/// Listeleme sırasında kullanılacak filtre modeli
class RideFilter {
  DateTime? date; // sadece gün
  int? minSeats;

  // İl / ilçe
  String? fromCity;
  String? fromDistrict;
  String? toCity;
  String? toDistrict;

  // Fiyat filtresi
  bool priceActive = false;
  double? minPrice;
  double? maxPrice;

  RideFilter({
    this.date,
    this.minSeats,
    this.fromCity,
    this.fromDistrict,
    this.toCity,
    this.toDistrict,
    this.priceActive = false,
    this.minPrice,
    this.maxPrice,
  });

  RideFilter copy() => RideFilter(
        date: date,
        minSeats: minSeats,
        fromCity: fromCity,
        fromDistrict: fromDistrict,
        toCity: toCity,
        toDistrict: toDistrict,
        priceActive: priceActive,
        minPrice: minPrice,
        maxPrice: maxPrice,
      );

  void clear() {
    date = null;
    minSeats = null;
    fromCity = null;
    fromDistrict = null;
    toCity = null;
    toDistrict = null;
    priceActive = false;
    minPrice = null;
    maxPrice = null;
  }

  bool get isActive {
    final hasFrom = (fromCity ?? '').trim().isNotEmpty || (fromDistrict ?? '').trim().isNotEmpty;
    final hasTo = (toCity ?? '').trim().isNotEmpty || (toDistrict ?? '').trim().isNotEmpty;
    final hasPrice = priceActive && (minPrice != null || maxPrice != null);
    return date != null || minSeats != null || hasFrom || hasTo || hasPrice;
  }
}

class _OwnerVm {
  final String id;
  final String displayName;

  _OwnerVm({required this.id, required this.displayName});
}

class RidesListPage extends StatefulWidget {
  const RidesListPage({super.key});

  @override
  State<RidesListPage> createState() => _RidesListPageState();
}

class _RidesListPageState extends State<RidesListPage> {
  final _svc = RideService();
  final _client = Supabase.instance.client;

  final RideFilter _filter = RideFilter();

  bool _loading = true;
  List<Ride> _rides = [];
  Map<String, _OwnerVm> _owners = {};

  final _searchCtrl = TextEditingController();
  String _query = '';

  // ✅ JSON asset konum verisi
  bool _locLoading = false;
  bool _locReady = false;

  @override
  void initState() {
    super.initState();
    _ensureLocationsLoaded(); // JSON’dan iller/ilçeler
    _loadRides();

    _searchCtrl.addListener(() {
  setState(() => _query = _normTr(_searchCtrl.text));
});

  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String _friendlyError(Object e) {
    return 'İlanlar yüklenemedi. İnternet bağlantını kontrol edip tekrar dene.';
  }
  String _normTr(String s) {
  // "İ" -> "I" yapıp lower alırsak "i̇" (combining dot) problemi kalkar
  // sonra da oluşabilecek U+0307 (combining dot) temizlenir.
  return s
      .replaceAll('İ', 'I')
      .toLowerCase()
      .replaceAll('\u0307', '')
      .trim();
}


  Future<void> _ensureLocationsLoaded() async {
    if (_locReady || _locLoading) return;

    setState(() => _locLoading = true);
    try {
      await LocationService.instance.ensureLoaded();
      _locReady = true;
    } catch (e) {
      debugPrint('Location load error: $e');
      _toast('Konum verileri yüklenemedi. pubspec assets kontrol et.');
    } finally {
      if (mounted) setState(() => _locLoading = false);
    }
  }

  bool _matchesCityDistrict({
  required String field,
  String? city,
  String? district,
}) {
  final v = _normTr(field);
  final c = _normTr(city ?? '');
  final d = _normTr(district ?? '');

  if (c.isNotEmpty && !v.contains(c)) return false;
  if (d.isNotEmpty && !v.contains(d)) return false;
  return true;
}



  Future<void> _loadRides() async {
    setState(() => _loading = true);
    try {
      final list = await _svc.listWithFilters(
        date: _filter.date,
        minSeats: _filter.minSeats,
        minPrice: _filter.priceActive ? _filter.minPrice : null,
        maxPrice: _filter.priceActive ? _filter.maxPrice : null,
        limit: 200,
      );

      final filtered = list.where((r) {
        final okFrom = _matchesCityDistrict(
          field: r.fromCity,
          city: _filter.fromCity,
          district: _filter.fromDistrict,
        );
        if (!okFrom) return false;

        final okTo = _matchesCityDistrict(
          field: r.toCity,
          city: _filter.toCity,
          district: _filter.toDistrict,
        );
        return okTo;
      }).toList();

      // Owner isimleri
      final ownerIds = <String>{for (final r in filtered) r.ownerId}.toList();
      final ownersMap = <String, _OwnerVm>{};

      for (final ownerId in ownerIds) {
        try {
          final res = await _client
              .from('profiles')
              .select('full_name, username')
              .eq('id', ownerId)
              .maybeSingle();

          String displayName = 'Sürücü';
          if (res != null) {
            final m = Map<String, dynamic>.from(res as Map);
            final fullName = (m['full_name'] as String?)?.trim() ?? '';
            final username = (m['username'] as String?)?.trim() ?? '';
            if (fullName.isNotEmpty) {
              displayName = fullName;
            } else if (username.isNotEmpty) {
              displayName = username;
            }
          }
          ownersMap[ownerId] = _OwnerVm(id: ownerId, displayName: displayName);
        } catch (_) {
          ownersMap[ownerId] = _OwnerVm(id: ownerId, displayName: 'Sürücü');
        }
      }

      if (!mounted) return;
      setState(() {
        _rides = filtered;
        _owners = ownersMap;
      });
    } catch (e) {
      debugPrint('Rides load error: $e');
      _toast(_friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmtDate(DateTime? d) {
    if (d == null) return 'Hepsi';
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd.$mm.${d.year}';
  }

  String _fmtPriceRange() {
    if (!_filter.priceActive) return 'Hepsi';
    final min = _filter.minPrice;
    final max = _filter.maxPrice;
    if (min == null && max == null) return 'Hepsi';
    if (min != null && max == null) return '₺${min.toStringAsFixed(0)}+';
    if (min == null && max != null) return '₺0 - ₺${max.toStringAsFixed(0)}';
    return '₺${min!.toStringAsFixed(0)} - ₺${max!.toStringAsFixed(0)}';
  }

  List<Ride> get _filteredBySearch {
  if (_query.isEmpty) return _rides;

  return _rides.where((r) {
    final from = _normTr(r.fromCity);
    final to = _normTr(r.toCity);
    final note = _normTr(r.note ?? '');
    return from.contains(_query) || to.contains(_query) || note.contains(_query);
  }).toList();
}


  // ---------- UI helpers ----------
  Widget _pill({
    required IconData icon,
    required String text,
    Color? fg,
    Color? bg,
    Color? border,
  }) {
    final cs = Theme.of(context).colorScheme;
    final f = fg ?? cs.onSurface;
final b = bg ?? cs.surface;

    final br = border ?? const Color(0xFF000000).withAlpha(18);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: b,
        border: Border.all(color: br),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: f),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: f),
          ),
        ],
      ),
    );
  }

  // ✅ KART TASARIMI: SENİN KODUN (BOZMADIM)
  Widget _rideCard(Ride r) {
    final cs = Theme.of(context).colorScheme;

    final owner = _owners[r.ownerId];
    final driverName = owner?.displayName ?? 'Sürücü';
    final letter = driverName.isNotEmpty ? driverName[0].toUpperCase() : '?';

    final priceText = '₺${r.price.toStringAsFixed(0)}';
    final dateText = r.dateStr;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.pushNamed(context, '/ride-detail', arguments: r);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _pill(
                    icon: Icons.calendar_today,
                    text: dateText,
                    fg: cs.primary,
                    bg: cs.primary.withAlpha(18),
                    border: cs.primary.withAlpha(60),
                  ),
                  const Spacer(),
                  Text(
                    priceText,
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${r.fromCity} → ${r.toCity}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _pill(icon: Icons.event_seat, text: '${r.seats} koltuk'),
                  if ((r.note ?? '').trim().isNotEmpty)
                    _pill(
                      icon: Icons.info_outline,
                      text: 'Not var',
                      fg: cs.primary,
                      bg: cs.primary.withAlpha(18),
                      border: cs.primary.withAlpha(60),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    child: Text(letter, style: const TextStyle(fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      driverName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroSearch() {
    final cs = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white,
        border: Border.all(color: const Color(0xFF000000).withAlpha(18)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.search, color: cs.primary),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Ara (şehir / ilçe / not)',
                border: InputBorder.none,
                isDense: true,
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () => _searchCtrl.clear(),
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Filtreler',
            onPressed: _openFilterSheet,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.tune),
                if (_filter.isActive)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openFilterSheet() async {
    // Filtre sheet açılmadan konumları garanti et
    final provinces = LocationService.instance.provinceNames();
debugPrint('PROVINCES COUNT = ${provinces.length}');

    await _ensureLocationsLoaded();

    final temp = _filter.copy();

    bool useMinSeats = temp.minSeats != null;
    int tmpSeats = temp.minSeats ?? 1;

    bool priceActive = temp.priceActive;
    double tmpMinPrice = temp.minPrice ?? 0;
    double tmpMaxPrice = temp.maxPrice ?? 1000;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        Widget sectionTitle(String t) => Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 6),
              child: Text(t, style: const TextStyle(fontWeight: FontWeight.w900)),
            );

        String? safeValue(String? v, List<String> items) {
          final t = (v ?? '').trim();
          if (t.isEmpty) return null;
          return items.contains(t) ? t : null;
        }

        List<DropdownMenuItem<String?>> provinceItems(List<String> provinces) {
          return <DropdownMenuItem<String?>>[
            const DropdownMenuItem<String?>(value: null, child: Text('Seçme')),
            ...provinces.map(
              (p) => DropdownMenuItem<String?>(
                value: p,
                child: Text(p),
              ),
            ),
          ];
        }

        List<DropdownMenuItem<String?>> districtItemsFromJson(List<String> list) {
          final uniq = list.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet().toList()..sort();
          return <DropdownMenuItem<String?>>[
            const DropdownMenuItem<String?>(value: null, child: Text('Seçme')),
            ...uniq.map(
              (d) => DropdownMenuItem<String?>(
                value: d,
                child: Text(d),
              ),
            ),
          ];
        }

        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 10,
            bottom: 16 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: StatefulBuilder(
            builder: (context, setModalState) {
              final dateLabel = _fmtDate(temp.date);

              final provinces = LocationService.instance.provinceNames();

              final fromProvinceValue = safeValue(temp.fromCity, provinces);
              final fromDistrictList = (fromProvinceValue == null)
                  ? <String>[]
                  : LocationService.instance.districtsOf(fromProvinceValue);
              final fromDistrictValue = safeValue(temp.fromDistrict, fromDistrictList);

              final toProvinceValue = safeValue(temp.toCity, provinces);
              final toDistrictList = (toProvinceValue == null)
                  ? <String>[]
                  : LocationService.instance.districtsOf(toProvinceValue);
              final toDistrictValue = safeValue(temp.toDistrict, toDistrictList);

              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.tune),
                        const SizedBox(width: 8),
                        const Text('Filtreler', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                        const Spacer(),
                        TextButton(
                          onPressed: () {
                            setModalState(() {
                              temp.clear();
                              useMinSeats = false;
                              tmpSeats = 1;

                              priceActive = false;
                              tmpMinPrice = 0;
                              tmpMaxPrice = 1000;
                            });
                          },
                          child: const Text('Sıfırla'),
                        ),
                      ],
                    ),

                    if (_locLoading || provinces.isEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: LinearProgressIndicator(minHeight: 3),
                      ),
                      const Text(
                        'Konum verileri yükleniyor...',
                        style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600),
                      ),
                    ],

                    sectionTitle('Tarih'),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today, size: 18),
                            label: Text(dateLabel),
                            onPressed: () async {
                              final now = DateTime.now();
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: temp.date ?? now,
                                firstDate: DateTime(now.year - 1),
                                lastDate: now.add(const Duration(days: 365)),
                              );
                              if (picked != null) {
                                setModalState(() {
                                  temp.date = DateTime(picked.year, picked.month, picked.day);
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Tarihi temizle',
                          onPressed: () => setModalState(() => temp.date = null),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),

                    sectionTitle('Kalkış (İl / İlçe)'),
                    DropdownButtonFormField<String?>(
                      value: fromProvinceValue,
                      items: provinceItems(provinces),
                      onChanged: provinces.isEmpty
                          ? null
                          : (v) {
                              setModalState(() {
                                temp.fromCity = v;
                                temp.fromDistrict = null;
                              });
                            },
                      decoration: const InputDecoration(
                        labelText: 'Kalkış ili',
                        prefixIcon: Icon(Icons.my_location),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      value: fromDistrictValue,
                      items: districtItemsFromJson(fromDistrictList),
                      onChanged: (fromProvinceValue == null) ? null : (v) => setModalState(() => temp.fromDistrict = v),
                      decoration: InputDecoration(
                        labelText: 'Kalkış ilçesi',
                        prefixIcon: const Icon(Icons.location_searching),
                        helperText: fromProvinceValue == null ? 'Önce il seç' : null,
                      ),
                    ),

                    sectionTitle('Varış (İl / İlçe)'),
                    DropdownButtonFormField<String?>(
                      value: toProvinceValue,
                      items: provinceItems(provinces),
                      onChanged: provinces.isEmpty
                          ? null
                          : (v) {
                              setModalState(() {
                                temp.toCity = v;
                                temp.toDistrict = null;
                              });
                            },
                      decoration: const InputDecoration(
                        labelText: 'Varış ili',
                        prefixIcon: Icon(Icons.location_on),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      value: toDistrictValue,
                      items: districtItemsFromJson(toDistrictList),
                      onChanged: (toProvinceValue == null) ? null : (v) => setModalState(() => temp.toDistrict = v),
                      decoration: InputDecoration(
                        labelText: 'Varış ilçesi',
                        prefixIcon: const Icon(Icons.place),
                        helperText: toProvinceValue == null ? 'Önce il seç' : null,
                      ),
                    ),

                    sectionTitle('Minimum koltuk'),
                    Row(
                      children: [
                        const Text('Aktif et'),
                        const Spacer(),
                        Switch(
                          value: useMinSeats,
                          onChanged: (v) => setModalState(() => useMinSeats = v),
                        ),
                      ],
                    ),
                    if (useMinSeats) ...[
                      Slider(
                        value: tmpSeats.toDouble(),
                        min: 1,
                        max: 8,
                        divisions: 7,
                        label: '$tmpSeats',
                        onChanged: (v) => setModalState(() => tmpSeats = v.round()),
                      ),
                      Text('En az $tmpSeats koltuk'),
                    ] else
                      const Text('Belirtilmedi', style: TextStyle(color: Colors.grey)),

                    sectionTitle('Fiyat'),
                    Row(
                      children: [
                        const Text('Aktif et'),
                        const Spacer(),
                        Switch(
                          value: priceActive,
                          onChanged: (v) => setModalState(() => priceActive = v),
                        ),
                      ],
                    ),
                    if (priceActive) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              initialValue: tmpMinPrice.toStringAsFixed(0),
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Min (₺)',
                                prefixIcon: Icon(Icons.payments),
                              ),
                              onChanged: (v) {
                                final n = double.tryParse(v.trim());
                                if (n != null) setModalState(() => tmpMinPrice = n);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              initialValue: tmpMaxPrice.toStringAsFixed(0),
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Max (₺)',
                                prefixIcon: Icon(Icons.payments_outlined),
                              ),
                              onChanged: (v) {
                                final n = double.tryParse(v.trim());
                                if (n != null) setModalState(() => tmpMaxPrice = n);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Seçili: ₺${tmpMinPrice.toStringAsFixed(0)} - ₺${tmpMaxPrice.toStringAsFixed(0)}',
                        style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.w600),
                      ),
                    ] else
                      const Text('Belirtilmedi', style: TextStyle(color: Colors.grey)),

                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.check),
                        label: const Text('Uygula'),
                        onPressed: () {
                          setState(() {
                            _filter.date = temp.date;
                            _filter.minSeats = useMinSeats ? tmpSeats : null;

                            _filter.fromCity = temp.fromCity;
                            _filter.fromDistrict = temp.fromDistrict;
                            _filter.toCity = temp.toCity;
                            _filter.toDistrict = temp.toDistrict;

                            _filter.priceActive = priceActive;
                            if (priceActive) {
                              _filter.minPrice = tmpMinPrice;
                              _filter.maxPrice = tmpMaxPrice;
                            } else {
                              _filter.minPrice = null;
                              _filter.maxPrice = null;
                            }
                          });

                          Navigator.pop(ctx);
                          _loadRides();
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _filtersSummary() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'Tarih: ${_fmtDate(_filter.date)} · Fiyat: ${_fmtPriceRange()}',
          style: TextStyle(
            color: Colors.grey[700],
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    final cs = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: cs.primary.withAlpha(18),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(Icons.event_busy, color: cs.primary, size: 34),
            ),
            const SizedBox(height: 12),
            const Text(
              'Şu an ilan bulunamadı',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              'Arama kelimesini değiştir veya filtreleri sıfırla.',
              style: TextStyle(color: Colors.grey[700]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _filter.clear();
                  _searchCtrl.clear();
                });
                _loadRides();
              },
              icon: const Icon(Icons.filter_alt_off),
              label: const Text('Filtreleri sıfırla'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filteredBySearch;

    return Scaffold(
      appBar: AppBar(
        title: const Text('İlanlar'),
        actions: [
          IconButton(
            tooltip: 'Filtreler',
            icon: const Icon(Icons.tune),
            onPressed: _openFilterSheet,
          ),
        ],
      ),
      body: Column(
        children: [
          _heroSearch(),
          _filtersSummary(),
          const SizedBox(height: 6),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : list.isEmpty
                    ? _emptyState()
                    : RefreshIndicator(
                        onRefresh: _loadRides,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 90),
                          itemCount: list.length,
                          itemBuilder: (context, index) => _rideCard(list[index]),
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('İlan Oluştur'),
        onPressed: () => Navigator.pushNamed(context, '/create-ride'),
      ),
    );
  }
}
