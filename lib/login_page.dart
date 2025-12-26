import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'register_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _busy = false;
  String? _error;

  // ✅ Rate limit yememek için cooldown
  int _cooldown = 0;
  Timer? _cooldownTimer;

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    setState(() => _cooldown = seconds);

    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  bool _isValidEmail(String email) {
    final re = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    return re.hasMatch(email);
  }

  String _friendlyAuthError(AuthException e) {
    final msg = e.message.toLowerCase();

    if (msg.contains('invalid login credentials') ||
        (msg.contains('invalid') && msg.contains('credentials'))) {
      return 'E-posta veya şifre hatalı.';
    }

    if (msg.contains('email not confirmed')) {
      return 'E-posta doğrulanmamış. Gelen kutundaki doğrulama mailini kontrol et.';
    }

    if (msg.contains('too many') || msg.contains('rate')) {
      return 'Çok fazla deneme yapıldı. Lütfen biraz sonra tekrar deneyin.';
    }

    return e.message;
  }

  Future<void> _signIn() async {
    final email = _email.text.trim();
    final password = _password.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'E-posta ve şifre boş olamaz.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final res = await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (!mounted) return;

      if (res.user != null) {
        Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
      } else {
        setState(() => _error = 'Giriş başarısız. Lütfen bilgilerini kontrol et.');
      }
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

  Future<void> _resetPassword() async {
    // ✅ Cooldown aktifse yeniden istek atma
    if (_cooldown > 0) {
      _snack('Lütfen $_cooldown sn bekleyip tekrar deneyin.');
      return;
    }

    final email = _email.text.trim();

    if (email.isEmpty) {
      setState(() => _error = 'Şifre sıfırlamak için e-posta gir.');
      return;
    }
    if (!_isValidEmail(email)) {
      setState(() => _error = 'Lütfen geçerli bir e-posta adresi gir.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      // ✅ Mobilde deep link ile uygulamaya geri dön
      // Web'de whitelist/localhost karmaşası olmasın diye web'de boş bırakıyoruz.
      final String? redirectTo = kIsWeb ? null : 'goshare://reset-password';

      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        redirectTo: 'goshare://reset-password',
      );

      if (kDebugMode) {
        debugPrint('[RESET] resetPasswordForEmail OK | email=$email | redirectTo=$redirectTo');
      }

      if (!mounted) return;

      _snack(
        'Eğer bu e-posta ile kayıtlı bir hesabın varsa, şifre sıfırlama bağlantısı gönderilecektir.\n'
        'Gmail: Spam + Tüm Postalar (All Mail) klasörlerini kontrol et.\n'
        'Not: Projede saatlik e-posta limiti düşük olduğu için kısa süre içinde tekrar denemek mailin gelmemesine sebep olabilir.',
      );

      // ✅ Test aşamasında spam tıklamayı engelle: 10 dk
      // (2 emails/h limitinde pratikte “tekrar tekrar basma” sorununu azaltır.)
      _startCooldown(600);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _error = _friendlyAuthError(e));

      // Hata olsa bile spam tıklamayı azalt
      _startCooldown(120);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Bir hata oluştu. Lütfen tekrar deneyin.');
      _startCooldown(120);
    } finally {
      if (!mounted) return;
      setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('GoShare – Giriş')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _email,
                  decoration: InputDecoration(
                    labelText: 'E-posta',
                    border: inputBorder,
                  ),
                  keyboardType: TextInputType.emailAddress,
                  enabled: !_busy,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  decoration: InputDecoration(
                    labelText: 'Şifre',
                    border: inputBorder,
                  ),
                  obscureText: true,
                  enabled: !_busy,
                  onSubmitted: (_) {
                    if (!_busy) _signIn();
                  },
                ),
                const SizedBox(height: 12),
                if (_error != null) ...[
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _busy ? null : _signIn,
                    child: _busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Giriş yap'),
                  ),
                ),
                TextButton(
                  onPressed: (_busy || _cooldown > 0) ? null : _resetPassword,
                  child: Text(
                    _cooldown > 0 ? 'Tekrar dene: $_cooldown sn' : 'Şifremi unuttum',
                  ),
                ),
                const Divider(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const RegisterPage(),
                              ),
                            ),
                    child: const Text('Hesap oluştur'),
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
