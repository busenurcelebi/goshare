import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DeepLinkHandler extends StatefulWidget {
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  const DeepLinkHandler({
    super.key,
    required this.child,
    required this.navigatorKey,
  });

  @override
  State<DeepLinkHandler> createState() => _DeepLinkHandlerState();
}

class _DeepLinkHandlerState extends State<DeepLinkHandler> {
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;

  @override
  void initState() {
    super.initState();
    _handleInitial();
    _sub = _appLinks.uriLinkStream.listen(_handleUri);
  }

  Future<void> _handleInitial() async {
    try {
      final uri = await _appLinks.getInitialLink();
      if (uri != null) await _handleUri(uri);
    } catch (_) {}
  }

  Future<void> _handleUri(Uri uri) async {
    // goshare://reset-password?code=...
    final isReset = uri.scheme == 'goshare' && uri.host == 'reset-password';
    if (!isReset) return;

    // Supabase recovery session'ı kur
    try {
      await Supabase.instance.client.auth.getSessionFromUrl(uri);
    } catch (_) {
      // session kurulamazsa bile reset ekranına götür (sayfa kendi kontrol ediyor)
    }

    void go() {
      widget.navigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/reset-password',
        (r) => false,
      );
    }

    // Navigator henüz hazır değilse frame sonrasına bırak
    if (widget.navigatorKey.currentState == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => go());
    } else {
      go();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
