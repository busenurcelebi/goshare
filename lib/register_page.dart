import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _fullName = TextEditingController();

  bool _busy = false;
  bool _obscure = true;
  String _gender = 'na';
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _fullName.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    final sb = Supabase.instance.client;

    try {
      // Eğer Auth → URL Configuration içinde "Site URL" tanımlıysa
      // emailRedirectTo vermene gerek yok. İstersen buraya da ekleyebilirsin.
      final res = await sb.auth.signUp(
        email: _email.text.trim(),
        password: _password.text,
        data: {
          'full_name': _fullName.text.trim(),
          'gender': _gender,
        },
        // emailRedirectTo: 'http://localhost', // (isteğe bağlı)
      );

      final user = res.user;        // kullanıcı objesi
      final session = res.session;  // email confirm ON ise genelde null gelir

      // E-posta onayı AÇIKSA: session null olabilir → kayıt alındı, mail bekleniyor
      if (session == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Kayıt alındı. Lütfen e-postana gelen doğrulama linkine tıkla.',
              ),
            ),
          );
        }
        // Oturum yokken RLS gereği users tablosuna yazamayız.
        // Bu yüzden burada upsert yapmıyoruz. Doğrulama sonrası ilk girişte yapacağız.
        if (mounted) Navigator.of(context).pop(); // Login sayfasına dön
        return;
      }

      // E-posta onayı KAPALIYSA: session dolu gelir → users tablosuna yaz
      if (user != null) {
        await sb.from('users').upsert({
          'id': user.id,
          'email': _email.text.trim(),
          'full_name': _fullName.text.trim(),
          'gender': _gender,
        });
      }

      if (mounted) Navigator.of(context).pop(); // Geri dön → LoginPage
    } on AuthException catch (e, st) {
      debugPrint('AuthException.message = ${e.message}');
      debugPrintStack(stackTrace: st);
      setState(() => _error = e.message);
    } catch (e, st) {
      debugPrint('Generic error: $e');
      debugPrintStack(stackTrace: st);
      setState(() => _error = 'Beklenmeyen hata: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inputBorder = OutlineInputBorder(borderRadius: BorderRadius.circular(12));
    return Scaffold(
      appBar: AppBar(title: const Text('Hesap oluştur')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                  controller: _fullName,
                  decoration: InputDecoration(labelText: 'Ad Soyad', border: inputBorder),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Ad Soyad gerekli' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _gender,
                  items: const [
                    DropdownMenuItem(value: 'na', child: Text('Belirtmek istemiyorum')),
                    DropdownMenuItem(value: 'female', child: Text('Kadın')),
                    DropdownMenuItem(value: 'male', child: Text('Erkek')),
                  ],
                  onChanged: (v) => setState(() => _gender = v ?? 'na'),
                  decoration: InputDecoration(labelText: 'Cinsiyet', border: inputBorder),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _email,
                  decoration: InputDecoration(labelText: 'E-posta', border: inputBorder),
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) {
                    final t = v?.trim() ?? '';
                    if (t.isEmpty) return 'E-posta gerekli';
                    if (!t.contains('@') || !t.contains('.')) return 'Geçerli bir e-posta gir';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  decoration: InputDecoration(
                    labelText: 'Şifre (min 6 karakter)',
                    border: inputBorder,
                    suffixIcon: IconButton(
                      icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  obscureText: _obscure,
                  validator: (v) => (v == null || v.length < 6) ? 'En az 6 karakter' : null,
                ),
                const SizedBox(height: 12),
                if (_error != null)
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _busy ? null : _signUp,
                    child: _busy
                        ? const SizedBox(
                            width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Kaydol'),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
