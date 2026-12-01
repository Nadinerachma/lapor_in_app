
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'pages/auth_gate.dart';
import 'pages/home_page.dart';
import 'repositories/lapor_in_repository.dart';
import 'services/api_client.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  final Future<bool> Function()? checkSessionOverride;
  final Future<void> Function(String nimNip, String password)?
      loginOverride;

  const MyApp({
    super.key,
    this.checkSessionOverride,
    this.loginOverride,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  LaporInRepository? _repository;

  LaporInRepository get _repo {
    return _repository ??= LaporInRepository(
      apiClient: ApiClient(
        baseUrl: kIsWeb
            ? 'http://127.0.0.1:8000/api/v1'
            : 'http://10.0.2.2:8000/api/v1',
      ),
    );
  }

  Future<bool> _checkSession() async {
    try {
      final String? token = await _repo.getToken();
      return token != null && token.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> _handleLogin(
    String nimNip,
    String password,
  ) async {
    await _repo.login(
      nimNip: nimNip,
      password: password,
    );

    final String? token = await _repo.getToken();

    if (token == null || token.isEmpty) {
      throw ApiException(
        message: 'Token tidak ditemukan pada respons login server.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Provider<LaporInRepository>(
      create: (_) => _repo,
      child: MaterialApp(
        title: 'LAPOR-IN',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
          ),
          useMaterial3: true,
        ),
        home: AuthGate(
          checkSession:
              widget.checkSessionOverride ?? _checkSession,
          onLogin: widget.loginOverride ?? _handleLogin,
          homePage: const HomePage(),
        ),
      ),
    );
  }
}
