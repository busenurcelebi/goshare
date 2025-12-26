import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'login_page.dart';
import 'pages/home_page.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _appLinks = AppLinks();

  StreamSubscription<Uri>? _linkSub;
  StreamSubscription<AuthState>? _authSub;

  bool _routingToReset = false;

  @override
  void initState() {
    super.initState();

    // 1) Cold start: uygulama linkle açıldıysa initial linki yakala
    _handleInitialLink();

    // 2) Warm start: uygulama açıkken gelen linkleri yakala
    _linkSub = _appLinks.uriLinkStream.listen((uri) async {
      await _handleUri(uri);
    }, onError: (_) {});

    // 3) Supabase event (backup)
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.passwordRecovery) {
        _goReset();
      }
    });

    // 4) Web fragment (sende vardı) — güvence olarak dursun
    _routeIfRecoveryFragment();
  }

  Future<void> _handleInitialLink() async {
    try {
      final uri = await _appLinks.getInitialLink();
      if (uri != null) {
        await _handleUri(uri);
      }
    } catch (_) {
      // sessiz geç
    }
  }

  Future<void> _handleUri(Uri uri) async {
    // Linkimiz: goshare://reset-password ...
    final isReset = uri.scheme == 'goshare' && uri.host == 'reset-password';
    if (!isReset) return;

    if (kDebugMode) debugPrint('[DL] uri=$uri');

    // Önce reset'e gideceğimizi işaretle (flash olmasın)
    if (!_routingToReset && mounted) setState(() => _routingToReset = true);

    // 1) En güvenlisi: getSessionFromUrl (fragment veya query fark etmez)
    bool sessionOk = false;
    try {
      await Supabase.instance.client.auth.getSessionFromUrl(uri);
      sessionOk = Supabase.instance.client.auth.currentSession != null;
      if (kDebugMode) debugPrint('[DL] getSessionFromUrl OK | sessionOk=$sessionOk');
    } catch (e) {
      if (kDebugMode) debugPrint('[DL] getSessionFromUrl ERROR: $e');
    }

    // 2) Bazı akışlarda sadece ?code= gelir -> exchange gerekir
    if (!sessionOk) {
      final code = uri.queryParameters['code'];
      if (code != null && code.isNotEmpty) {
        try {
          await Supabase.instance.client.auth.exchangeCodeForSession(code);
          sessionOk = Supabase.instance.client.auth.currentSession != null;
          if (kDebugMode) debugPrint('[DL] exchangeCodeForSession OK | sessionOk=$sessionOk');
        } catch (e) {
          if (kDebugMode) debugPrint('[DL] exchangeCodeForSession ERROR: $e');
        }
      }
    }

    // Ne olursa olsun reset ekranına götür (Reset sayfası artık session'ı bekleyecek)
    _goReset();
  }

  void _routeIfRecoveryFragment() {
    if (!kIsWeb) return;

    try {
      final frag = Uri.base.fragment; // access_token=...&type=recovery
      if (frag.isEmpty) return;

      final params = Uri.splitQueryString(frag);
      final type = (params['type'] ?? '').toLowerCase();

      if (type == 'recovery') {
        _goReset();
      }
    } catch (_) {}
  }

  void _goReset() {
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/reset-password',
        (route) => false,
      );
    });
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_routingToReset) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final session = Supabase.instance.client.auth.currentSession;

    if (session == null) return const LoginPage();
    return const HomePage();
  }
}
