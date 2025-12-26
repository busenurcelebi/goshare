import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ride.dart';
import '../services/ride_service.dart';
import 'chat_page.dart';

class UserProfilePage extends StatefulWidget {
  /// Bu profil hangi ilan üzerinden açıldıysa o ilanı taşıyoruz.
  /// Mesajlaşma aynı ilan context’inde olsun diye.
  final Ride ride;

  /// Profilini göreceğimiz kullanıcının id’si (genelde ride.ownerId)
  final String userId;

  const UserProfilePage({
    super.key,
    required this.ride,
    required this.userId,
  });

  @override
  State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> {
  final _c = Supabase.instance.client;
  final _rideSvc = RideService();

  bool _loading = true;

  String _displayName = 'Kullanıcı';
  String? _username;
  String? _phone;
  String? _avatarUrl;
  int _driverRideCount = 0;

  String get _myId => _c.auth.currentUser!.id;
  bool get _isMe => widget.userId == _myId;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    setState(() => _loading = true);
    try {
      final res = await _c
          .from('profiles')
          .select('full_name, username, phone, avatar_url')
          .eq('id', widget.userId)
          .maybeSingle();

      if (res != null) {
        final m = Map<String, dynamic>.from(res as Map);

        final fullName = (m['full_name'] as String?)?.trim();
        final username = (m['username'] as String?)?.trim();

        _displayName = (fullName != null && fullName.isNotEmpty)
            ? fullName
            : (username != null && username.isNotEmpty)
                ? username
                : 'Kullanıcı';

        _username = username;
        _phone = (m['phone'] as String?)?.trim();
        _avatarUrl = (m['avatar_url'] as String?)?.trim();
      }

      try {
        final count = await _rideSvc.countRidesByOwner(widget.userId);
        _driverRideCount = count;
      } catch (_) {
        _driverRideCount = 0;
      }

      if (!mounted) return;
      setState(() {});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profil yüklenemedi: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openChat() async {
    if (_isMe) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatPage(
          ride: widget.ride,
          receiverId: widget.userId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final avatarLetter =
        _displayName.isNotEmpty ? _displayName[0].toUpperCase() : '?';

    final hasAvatar = _avatarUrl != null && _avatarUrl!.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // ÜST KART
                  Card(
                    elevation: 0.6,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundImage:
                                hasAvatar ? NetworkImage(_avatarUrl!.trim()) : null,
                            child: hasAvatar
                                ? null
                                : Text(
                                    avatarLetter,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _displayName,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                if (_username != null &&
                                    _username!.trim().isNotEmpty)
                                  Text(
                                    '@${_username!.trim()}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: Colors.grey[700],
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.route, size: 18),
                                    const SizedBox(width: 6),
                                    Text(
                                      _driverRideCount > 0
                                          ? 'İlan sayısı: $_driverRideCount'
                                          : 'İlan sayısı: -',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // BİLGİLER
                  Card(
                    elevation: 0.4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          _InfoRow(
                            icon: Icons.phone,
                            label: 'Telefon',
                            value: (_phone == null || _phone!.isEmpty)
                                ? 'Gizli / belirtilmemiş'
                                : _phone!,
                          ),
                          const SizedBox(height: 10),
                          _InfoRow(
                            icon: Icons.directions_car,
                            label: 'İlan',
                            value:
                                '${widget.ride.fromCity} → ${widget.ride.toCity}',
                          ),
                          const SizedBox(height: 10),
                          _InfoRow(
                            icon: Icons.calendar_today,
                            label: 'Tarih',
                            value: widget.ride.dateStr,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const Spacer(),

                  // MESAJ BUTONU
                  if (!_isMe)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.message),
                        label: const Text('Mesaj Gönder'),
                        onPressed: _openChat,
                      ),
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.person),
                        label: const Text('Bu senin profilin'),
                        onPressed: null,
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
