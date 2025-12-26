import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ride.dart';
import '../models/profile.dart';

class RideParticipantsPage extends StatefulWidget {
  final Ride ride;

  const RideParticipantsPage({super.key, required this.ride});

  @override
  State<RideParticipantsPage> createState() => _RideParticipantsPageState();
}

class _RideParticipantsPageState extends State<RideParticipantsPage> {
  final _client = Supabase.instance.client;

  bool _loading = true;
  List<_ParticipantView> _items = [];

  String _userMessage(Object e) {
    final s = e.toString();
    if (s.startsWith('Exception: ')) return s.substring('Exception: '.length);
    return 'Bir hata oluştu. Lütfen tekrar deneyin.';
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      // 1) ride_participants tablosundan user_id + created_at çek
      final rows = await _client
          .from('ride_participants')
          .select('user_id, created_at')
          .eq('ride_id', widget.ride.id)
          .order('created_at', ascending: true);

      final list = (rows as List)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      if (list.isEmpty) {
        if (!mounted) return;
        setState(() => _items = []);
        return;
      }

      // 2) Her user_id için profili PARAREL çek (aynı yaklaşım, daha hızlı)
      final futures = list.map((row) async {
        final uid = row['user_id'] as String;

        final profileData = await _client
            .from('profiles')
            .select()
            .eq('id', uid)
            .maybeSingle();

        if (profileData == null) return null;

        final profile = ProfileModel.fromMap(
          Map<String, dynamic>.from(profileData),
        );

        final createdAtStr = row['created_at'] as String?;
        final joinedAt =
            createdAtStr != null ? DateTime.tryParse(createdAtStr) : null;

        return _ParticipantView(profile: profile, joinedAt: joinedAt);
      }).toList();

      final result = (await Future.wait(futures))
          .whereType<_ParticipantView>()
          .toList();

      if (!mounted) return;
      setState(() => _items = result);
   } catch (e) {
  _snack(_userMessage(e));
}
finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ride = widget.ride;

    Widget body;

    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      // ✅ Boşken de RefreshIndicator çalışsın diye her durumda ListView veriyoruz
      body = RefreshIndicator(
        onRefresh: _load,
        child: _items.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('Bu yolculuğa henüz kimse katılmadı.')),
                ],
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: _items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = _items[index];
                  final p = item.profile;

                  final name =
                      p.fullName ?? p.username ?? 'İsimsiz kullanıcı';
                  final phone = p.phone ?? '-';

                  String joinedText = '';
                  if (item.joinedAt != null) {
                    final d = item.joinedAt!;
                    joinedText =
                        'Katılma zamanı: ${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year} '
                        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
                  }

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Telefon: $phone',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          if (joinedText.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              joinedText,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Katılanlar - ${ride.fromCity} → ${ride.toCity}'),
      ),
      body: body,
    );
  }
}

class _ParticipantView {
  final ProfileModel profile;
  final DateTime? joinedAt;

  _ParticipantView({
    required this.profile,
    required this.joinedAt,
  });
}
