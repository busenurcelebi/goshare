import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/profile.dart';
import '../services/profile_service.dart';


class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _svc = ProfileService();

  final _usernameCtrl = TextEditingController();
  final _fullNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  ProfileModel? _profile;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await _svc.getCurrentProfile();

      if (!mounted) return; // await sonrası güvenlik
      setState(() {
        _profile = p;
        _usernameCtrl.text = p?.username ?? '';
        _fullNameCtrl.text = p?.fullName ?? '';
        _phoneCtrl.text = p?.phone ?? '';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return; // await sonrası güvenlik
      setState(() => _loading = false);
      _showSnack('Profil yüklenemedi: $e');
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _profile == null) return;
    setState(() => _saving = true);

    try {
      _profile!
        ..username = _usernameCtrl.text.trim().isEmpty ? null : _usernameCtrl.text.trim()
        ..fullName = _fullNameCtrl.text.trim().isEmpty ? null : _fullNameCtrl.text.trim()
        ..phone = _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim();

      await _svc.updateProfile(_profile!);

      if (!mounted) return; // await sonrası güvenlik
      _showSnack('Profil güncellendi 🎉');
    } catch (e) {
      if (!mounted) return; // await sonrası güvenlik
      _showSnack('Kaydetme hatası: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _fullNameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      // DİKKAT: Burada const kullanmıyoruz (CircularProgressIndicator const değil)
      return Scaffold(
        appBar: AppBar(title: const Text('Profil')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final email = Supabase.instance.client.auth.currentUser?.email ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        actions: [
          IconButton(
            tooltip: 'Çıkış Yap',
            onPressed: () async {
              await _svc.signOut();
              if (mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
              }
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                CircleAvatar(
                  radius: 42,
                  backgroundImage: (_profile?.avatarUrl?.isNotEmpty ?? false)
                      ? NetworkImage(_profile!.avatarUrl!)
                      : null,
                  child: (_profile?.avatarUrl?.isNotEmpty ?? false)
                      ? null
                      : const Icon(Icons.person, size: 42),
                ),
                const SizedBox(height: 12),
                Text(email, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 24),

                TextFormField(
                  controller: _usernameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Kullanıcı adı',
                    prefixIcon: Icon(Icons.attribution),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v == null) return null;
                    if (v.trim().isNotEmpty && v.trim().length < 3) {
                      return 'En az 3 karakter olmalı';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _fullNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ad Soyad',
                    prefixIcon: Icon(Icons.badge),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Telefon',
                    prefixIcon: Icon(Icons.phone),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final cleaned = v.replaceAll(RegExp(r'[^0-9+]'), '');
                    if (cleaned.length < 10) return 'Geçerli bir telefon gir';
                    return null;
                  },
                ),
                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : _save,
                    // DİKKAT: Burada const kaldırıldı
                    icon: _saving
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                    label: Text(_saving ? 'Kaydediliyor...' : 'Kaydet'),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    await _svc.signOut();
                    if (mounted) {
                      Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
                    }
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Çıkış Yap'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
