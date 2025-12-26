import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _p1 = TextEditingController();
  final _p2 = TextEditingController();

  bool _busy = false;
  String? _error;

  bool _checkingSession = true;
  bool _sessionReady = false;

  @override
  void initState() {
    super.initState();
    _waitForRecoverySession();
  }

  Future<void> _waitForRecoverySession() async {
    // 0) hemen kontrol
    bool ok = Supabase.instance.client.auth.currentSession != null;

    // 1) race condition için: 2.5sn boyunca kısa aralıklarla tekrar bak
    if (!ok) {
      for (int i = 0; i < 10; i++) {
        await Future.delayed(const Duration(milliseconds: 250));
        ok = Supabase.instance.client.auth.currentSession != null;
        if (ok) break;
      }
    }

    if (!mounted) return;
    setState(() {
      _sessionReady = ok;
      _checkingSession = false;
    });
  }

  @override
  void dispose() {
    _p1.dispose();
    _p2.dispose();
    super.dispose();
  }

  String _friendlyAuthError(AuthException e) {
    final msg = e.message.toLowerCase();

    if (msg.contains('session') ||
        msg.contains('invalid') ||
        msg.contains('expired') ||
        msg.contains('otp') ||
        msg.contains('token') ||
        msg.contains('not found')) {
      return 'Şifre sıfırlama bağlantısı geçersiz veya süresi dolmuş. '
          'Lütfen tekrar "Şifremi unuttum" ile yeni bağlantı isteyin.';
    }

    if (msg.contains('password') && msg.contains('weak')) {
      return 'Şifre çok zayıf. Daha güçlü bir şifre deneyin.';
    }

    return e.message;
  }

  Future<void> _submit() async {
    if (_checkingSession) return;

    if (!_sessionReady) {
      setState(() => _error = 'Şifre sıfırlama oturumu bulunamadı. Lütfen yeni link isteyin.');
      return;
    }

    final a = _p1.text.trim();
    final b = _p2.text.trim();

    if (a.isEmpty || b.isEmpty) {
      setState(() => _error = 'Şifre alanları boş olamaz.');
      return;
    }
    if (a.length < 6) {
      setState(() => _error = 'Şifre en az 6 karakter olmalı.');
      return;
    }
    if (a != b) {
      setState(() => _error = 'Şifreler eşleşmiyor.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: a),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Şifre güncellendi. Lütfen tekrar giriş yapın.')),
      );

      // signOut bazen ağ hatası fırlatabiliyor -> crash olmasın diye sar
      try {
        await Supabase.instance.client.auth.signOut();
      } catch (_) {}

      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _error = _friendlyAuthError(e));
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Bir hata oluştu. Lütfen tekrar deneyin.');
    } finally {
      if (!mounted) return;
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Şifre Sıfırla')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _checkingSession
                ? const Center(child: CircularProgressIndicator())
                : !_sessionReady
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Şifre sıfırlama oturumu bulunamadı.\n'
                            'Link süresi dolmuş olabilir veya link doğru işlenmemiş olabilir.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: () => Navigator.pushNamedAndRemoveUntil(
                                context,
                                '/login',
                                (_) => false,
                              ),
                              child: const Text('Giriş ekranına dön'),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextField(
                            controller: _p1,
                            enabled: !_busy,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: 'Yeni şifre',
                              border: inputBorder,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _p2,
                            enabled: !_busy,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: 'Yeni şifre (tekrar)',
                              border: inputBorder,
                            ),
                            onSubmitted: (_) => _busy ? null : _submit(),
                          ),
                          const SizedBox(height: 12),
                          if (_error != null) ...[
                            Text(_error!, style: const TextStyle(color: Colors.red)),
                            const SizedBox(height: 8),
                          ],
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _busy ? null : _submit,
                              child: _busy
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Text('Şifreyi güncelle'),
                            ),
                          ),
                        ],
                      ),
          ),
        ),
      ),
    );
  }
}
