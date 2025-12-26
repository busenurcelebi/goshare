import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ride.dart';
import '../services/ride_service.dart';

import 'my_messages_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _c = Supabase.instance.client;
  final _rideSvc = RideService();

  int _unread = 0;

  bool _loadingJoined = true;
  List<Ride> _joined = [];

  String get _myId => _c.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    _loadUnread();
    _loadJoinedRides();
  }

  Future<void> _loadUnread() async {
    try {
      final data = await _c
          .from('messages')
          .select('id')
          .eq('receiver_id', _myId)
          .eq('is_read', false);

      if (!mounted) return;
      setState(() => _unread = (data as List).length);
    } catch (_) {}
  }

  Future<void> _loadJoinedRides() async {
    setState(() => _loadingJoined = true);
    try {
      final list = await _rideSvc.myJoinedRides(limit: 8);
      if (!mounted) return;
      setState(() => _joined = list);
    } catch (e) {
  if (!mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(e.toString())),
  );
  debugPrint('myJoinedRides error: $e');
}
 finally {
      if (mounted) setState(() => _loadingJoined = false);
    }
  }

  Future<void> _signOut() async {
    await _c.auth.signOut();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    }
  }

  void _goCreateRide() {
    // Eğer sende route farklıysa burayı değiştir:
    Navigator.pushNamed(context, '/create-ride');
  }

  @override
  Widget build(BuildContext context) {
    final user = _c.auth.currentUser;
    final name =
        (user?.userMetadata?['full_name'] as String?) ?? 'GoShare Kullanıcısı';

    final theme = Theme.of(context);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _goCreateRide,
        icon: const Icon(Icons.add),
        label: const Text('İlan Oluştur'),
        
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,

      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              sliver: SliverList(
                delegate: SliverChildListDelegate(
                  [
                    /// 🔹 HERO HEADER
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(
                          colors: [
                            theme.colorScheme.primary,
                            theme.colorScheme.primary.withAlpha(200),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Hoş geldin 👋',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Bugün nereye gidiyoruz?',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const CircleAvatar(
                            radius: 26,
                            backgroundColor: Colors.white,
                            child: Icon(Icons.directions_car),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    /// 🔹 KATILDIĞIM YOLCULUKLAR
                    Row(
                      children: [
                        const Text(
                          'Katıldığım Yolculuklar',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Yenile',
                          onPressed: _loadJoinedRides,
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 176,
                      child: _loadingJoined
                          ? const Center(child: CircularProgressIndicator())
                          : (_joined.isEmpty
                              ? _EmptyJoinedCard(
                                  onTap: () =>
                                      Navigator.pushNamed(context, '/rides'),
                                )
                              : ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _joined.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 12),
                                  itemBuilder: (context, i) {
                                    final r = _joined[i];
                                    return _JoinedRideCard(
                                      ride: r,
                                      onTap: () => Navigator.pushNamed(
                                        context,
                                        '/ride-detail',
                                        arguments: r,
                                      ),
                                    );
                                  },
                                )),
                    ),

                    const SizedBox(height: 18),

                    /// 🔹 KISAYOLLAR
                    const Text(
                      'Kısayollar',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),

            /// 🔹 DASHBOARD CARDS
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid(
                delegate: SliverChildListDelegate(
                  [
                    _DashboardCard(
                      icon: Icons.search,
                      title: 'İlanlara Göz At',
                      subtitle: 'Yolculukları keşfet',
                      onTap: () => Navigator.pushNamed(context, '/rides'),
                    ),
                    _DashboardCard(
                      icon: Icons.directions_car,
                      title: 'Benim İlanlarım',
                      subtitle: 'Oluşturdukların',
                      onTap: () => Navigator.pushNamed(context, '/my-rides'),
                    ),
                    _DashboardCard(
                      icon: Icons.person,
                      title: 'Profilim',
                      subtitle: 'Hesap ayarları',
                      onTap: () => Navigator.pushNamed(context, '/profile'),
                    ),
                    _DashboardCard(
                      icon: Icons.chat_bubble_outline,
                      title: 'Mesajlarım',
                      subtitle: _unread > 0
                          ? '$_unread okunmamış mesaj'
                          : 'Sohbetlerin',
                      highlight: _unread > 0,
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const MyMessagesPage(),
                          ),
                        );
                        _loadUnread();
                      },
                    ),
                  ],
                ),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 2,
  crossAxisSpacing: 14,
  mainAxisSpacing: 14,
  mainAxisExtent: 170, // ← bunu ekle
),

              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 10)),

            /// 🔹 ÇIKIŞ
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                child: Center(
                  child: TextButton.icon(
                    onPressed: _signOut,
                    icon: const Icon(Icons.logout),
                    label: const Text('Çıkış Yap'),
                    
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),

          ],
        ),
      ),
    );
  }
}

/// 🔹 KATILDIĞIM YOLCULUK KARTI
class _JoinedRideCard extends StatelessWidget {
  final Ride ride;
  final VoidCallback onTap;

  const _JoinedRideCard({
    required this.ride,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Ink(
        width: 280,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(12),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
          border: Border.all(color: Colors.black.withOpacity(0.06)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  ride.dateStr,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  '₺${ride.price.toStringAsFixed(0)}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${ride.fromCity} → ${ride.toCity}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _MiniPill(
                  icon: Icons.event_seat,
                  text: '${ride.seats} koltuk',
                ),
               
                if (ride.womenOnly)
                  const _MiniPill(
                    icon: Icons.lock,
                    text: 'Kadınlara özel',
                  ),
              ],
            ),
            const Spacer(),
            Row(
              children: const [
                Text(
                  'Detaya git',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
                Spacer(),
                Icon(Icons.chevron_right),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniPill extends StatelessWidget {
  final IconData icon;
  final String text;

  const _MiniPill({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.black.withOpacity(0.07)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: cs.primary),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _EmptyJoinedCard extends StatelessWidget {
  final VoidCallback onTap;

  const _EmptyJoinedCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Ink(
        width: 280,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.white,
          border: Border.all(color: Colors.black.withOpacity(0.07)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: const [
            Icon(Icons.info_outline),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Henüz bir yolculuğa katılmadın.\nİlanlara göz at.',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlight;

  const _DashboardCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(12),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
          border: highlight
              ? Border.all(
                  color: Theme.of(context).colorScheme.primary,
                  width: 1.6,
                )
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor:
                    Theme.of(context).colorScheme.primary.withAlpha(30),
                child: Icon(
                  icon,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              Expanded(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
