import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ride.dart';
import '../services/ride_service.dart';
import '../services/notification_service.dart';
import 'ride_participants_page.dart';
import 'user_profile_page.dart';

class RideDetailPage extends StatefulWidget {
  const RideDetailPage({super.key});

  @override
  State<RideDetailPage> createState() => _RideDetailPageState();
}

class _RideDetailPageState extends State<RideDetailPage> {
  final _svc = RideService();
  final _c = Supabase.instance.client;

  Ride? _ride;
  bool _loading = true;
  bool _loadingJoin = false;
  bool _hasJoined = false;
  int _participantCount = 0;

  bool _initialized = false;

  String _userMessage(Object e) {
    final s = e.toString();
    if (s.startsWith('Exception: ')) return s.substring('Exception: '.length);
    return s;
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final rideArg = ModalRoute.of(context)!.settings.arguments as Ride?;
    if (rideArg == null) {
      setState(() => _loading = false);
      return;
    }

    _ride = rideArg;
    _loadReservationState(rideArg.id, showGlobalLoading: true);
  }

  Future<void> _loadReservationState(
    String rideId, {
    bool showGlobalLoading = false,
  }) async {
    if (showGlobalLoading) {
      if (mounted) setState(() => _loading = true);
    }
    try {
      final joined = await _svc.hasJoined(rideId);
      final count = await _svc.getParticipantCount(rideId);
      if (!mounted) return;
      setState(() {
        _hasJoined = joined;
        _participantCount = count;
      });
    } catch (e) {
      // Burada teknik hata basmak yerine kullanıcı dostu göster.
      _snack('Katılım bilgisi alınamadı. Lütfen tekrar deneyin.');
    } finally {
      if (showGlobalLoading) {
        if (mounted) setState(() => _loading = false);
      }
    }
  }

  Future<void> _toggleJoin() async {
    final r = _ride;
    if (r == null) return;
    if (_loadingJoin) return; // double-tap koruması

    setState(() => _loadingJoin = true);

    try {
      if (_hasJoined) {
        // 1) DB: ayrıl
        await _svc.leaveRide(r.id);

        // 2) Bildirim iptali (başarısız olsa bile ayrılma geçerli)
        try {
          await NotificationService.instance.cancelRideReminder(r);
        } catch (_) {
          // Bildirim iptali başarısızsa kullanıcıyı kilitleme.
        }

        _snack('Yolculuktan ayrıldın.');
      } else {
        // 1) DB: katıl (RideService artık 23505 duplicate’i hata saymıyor)
        await _svc.joinRide(r.id);

        // 2) Bildirim kurma (başarısız olsa bile katılım geçerli)
        try {
          await NotificationService.instance.scheduleRideReminder(
            ride: r,
            isOwner: false,
          );
        } catch (_) {
          // Bildirim kurulamazsa katılım yine de geçerli; sadece mesajı yumuşat.
          _snack('Yolculuğa katıldın. (Hatırlatma kurulamadı)');
          return;
        }

        _snack('Yolculuğa katıldın. Hatırlatma kuruldu.');
      }
    } catch (e) {
      _snack(_userMessage(e));
    } finally {
      // ✅ En kritik değişiklik:
      // İşlem başarılı/başarısız fark etmeksizin state’i tekrar oku.
      await _loadReservationState(r.id, showGlobalLoading: false);
      if (mounted) setState(() => _loadingJoin = false);
    }
  }

  Future<String> _getDriverName(String ownerId) async {
    try {
      final res = await _c
          .from('profiles')
          .select('full_name, username')
          .eq('id', ownerId)
          .maybeSingle();

      if (res == null) return 'Sürücü';

      final fullName = (res['full_name'] as String?)?.trim() ?? '';
      final username = (res['username'] as String?)?.trim() ?? '';

      if (fullName.isNotEmpty) return fullName;
      if (username.isNotEmpty) return username;
      return 'Sürücü';
    } catch (_) {
      return 'Sürücü';
    }
  }

  void _openParticipants() {
    final r = _ride;
    if (r == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RideParticipantsPage(ride: r)),
    );
  }

  void _openDriverProfile() {
    final r = _ride;
    if (r == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UserProfilePage(
          ride: r,
          userId: r.ownerId,
        ),
      ),
    );
  }

@override
Widget build(BuildContext context) {
  final r = _ride;
  final cs = Theme.of(context).colorScheme;

  final isFull = (r != null) && (_participantCount >= r.seats) && !_hasJoined;



    return Scaffold(
      appBar: AppBar(title: const Text('İlan Detayı')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : r == null
              ? const Center(child: Text('İlan bulunamadı.'))
              : RefreshIndicator(
                  onRefresh: () => _loadReservationState(r.id, showGlobalLoading: false),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                    children: [
                      // HERO ROUTE CARD
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              cs.primary.withAlpha(30),
                              Colors.white,
                            ],
                          ),
                          border: Border.all(color: const Color(0xFF000000).withAlpha(18)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${r.fromCity} → ${r.toCity}',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _InfoPill(icon: Icons.calendar_today, label: r.dateStr),
                                _InfoPill(
                                  icon: Icons.location_city,
                                  label: r.isCityInside ? 'Şehir içi' : 'Şehir dışı',
                                ),
                                _InfoPill(icon: Icons.event_seat, label: 'Koltuk: ${r.seats}'),
                                _InfoPill(
                                  icon: Icons.payments,
                                  label: '₺${r.price.toStringAsFixed(0)}',
                                  strong: true,
                                ),
                              ],
                            ),
                            if ((r.note ?? '').trim().isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Text('Not', style: TextStyle(color: Colors.grey[700], fontWeight: FontWeight.w800)),
                              const SizedBox(height: 6),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  color: Colors.white,
                                  border: Border.all(color: const Color(0xFF000000).withAlpha(18)),
                                ),
                                child: Text(r.note!.trim()),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // DRIVER CARD
                      FutureBuilder<String>(
                        future: _getDriverName(r.ownerId),
                        builder: (context, snap) {
                          final driver = snap.data ?? 'Sürücü';
                          final letter = driver.isNotEmpty ? driver[0].toUpperCase() : '?';

                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 22,
                                    child: Text(letter, style: const TextStyle(fontWeight: FontWeight.w900)),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(driver, style: const TextStyle(fontWeight: FontWeight.w900)),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Katılan kişi sayısı: $_participantCount',
                                          style: TextStyle(color: Colors.grey[700], fontWeight: FontWeight.w600),
                                        ),
                                      ],
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    icon: const Icon(Icons.person),
                                    label: const Text('Profil'),
                                    onPressed: _openDriverProfile,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 10),

                      // INFO SECTION (small)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Icon(Icons.info_outline, color: cs.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _hasJoined
                                      ? 'Katılımın aktif. İstersen katılanları görebilir veya ayrılabilirsin.'
                                      : 'Katılım için aşağıdaki butondan işlemi tamamlayabilirsin.',
                                  style: TextStyle(color: Colors.grey[800], fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

      // STICKY ACTION BAR
      bottomNavigationBar: r == null
          ? null
          : SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: const Color(0xFF000000).withAlpha(18))),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
  onPressed: (_loadingJoin || isFull) ? null : _toggleJoin,
  child: _loadingJoin
      ? const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
      : Text(
          isFull
              ? 'Yolculuk Dolu'
              : (_hasJoined ? 'Yolculuktan Ayrıl' : 'Yolculuğa Katıl'),
        ),
),

                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.group),
                            label: const Text('Katılanlar'),
                            onPressed: _openParticipants,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.person_outline),
                            label: const Text('Sürücü'),
                            onPressed: _openDriverProfile,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool strong;

  const _InfoPill({
    required this.icon,
    required this.label,
    this.strong = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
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
          Icon(icon, size: 16, color: cs.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: strong ? FontWeight.w900 : FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
