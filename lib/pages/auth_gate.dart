
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../repositories/lapor_in_repository.dart';
import 'login_page.dart';

class AuthGate extends StatefulWidget {
  final Future<bool> Function() checkSession;
  final Future<void> Function(String nimNip, String password) onLogin;
  final Widget homePage;

  const AuthGate({
    super.key,
    required this.checkSession,
    required this.onLogin,
    required this.homePage,
  });

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _isChecking = true;
  bool _isAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Menghubungkan callback repository dengan AuthGate.
    context
        .read<LaporInRepository>()
        .setUnauthorizedHandler(_handleUnauthorized);
  }

  Future<void> _restoreSession() async {
    bool hasSession = false;

    try {
      hasSession = await widget.checkSession();
    } catch (_) {
      hasSession = false;
    }

    if (!mounted) return;

    setState(() {
      _isAuthenticated = hasSession;
      _isChecking = false;
    });
  }

  Future<void> _handleLogin(
    String nimNip,
    String password,
  ) async {
    await widget.onLogin(nimNip, password);

    if (!mounted) return;

    setState(() {
      _isAuthenticated = true;
    });
  }

  Future<void> _handleUnauthorized() async {
    if (!mounted || !_isAuthenticated) return;

    setState(() {
      _isAuthenticated = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Sesi telah berakhir. Silakan login kembali.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_isAuthenticated) {
      return widget.homePage;
    }

    return LoginPage(onLogin: _handleLogin);
  }
}
