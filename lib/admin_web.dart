import 'package:flutter/material.dart';

import 'main.dart' as donut;
import 'admin_theme_storage_stub.dart'
    if (dart.library.html) 'admin_theme_storage_web.dart'
    as theme_storage;

void main() => runApp(const AdminPortal());

class AdminPortal extends StatefulWidget {
  const AdminPortal({super.key, this.api});
  final donut.Api? api;
  @override
  State<AdminPortal> createState() => _AdminPortalState();
}

class _AdminPortalState extends State<AdminPortal> {
  late final donut.Api api = widget.api ?? donut.Api();
  final navigator = GlobalKey<NavigatorState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool signedIn = false;
  bool darkMode = theme_storage.loadDarkMode();
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    api.onSessionExpired = () {
      if (mounted) {
        navigator.currentState?.popUntil((route) => route.isFirst);
        setState(() {
          signedIn = false;
          error = 'Your session has expired. Please sign in again.';
        });
      }
    };
  }

  @override
  void dispose() {
    api.onSessionExpired = null;
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> signIn() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final session = await api.send('/login', {
        'email': email.text.trim(),
        'password': password.text,
      });
      api.token = session['token'] as String;
      final user = session['user'] as donut.RowData;
      if (user['role'] != 'ADMIN') {
        try {
          await api.send('/logout');
        } finally {
          api.token = null;
        }
        throw const donut.ApiException(
          'Please sign in with an administrator account.',
        );
      }
      if (mounted) {
        password.clear();
        setState(() => signedIn = true);
      }
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> logout() async {
    await api.send('/logout');
    api.token = null;
    if (mounted) setState(() => signedIn = false);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: navigator,
    title: 'Donut Admin',
    debugShowCheckedModeBanner: false,
    themeMode: signedIn && darkMode ? ThemeMode.dark : ThemeMode.light,
    darkTheme: ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: donut.adminBlue,
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color(0xff111923),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xff263241),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
      ),
    ),
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: donut.adminBlue,
        primary: donut.adminBlue,
      ),
      scaffoldBackgroundColor: const Color(0xfff0f3f7),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: donut.field,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
      ),
    ),
    home: signedIn
        ? donut.AdminHome(
            api: api,
            logout: logout,
            darkMode: darkMode,
            onDarkModeChanged: (value) {
              theme_storage.saveDarkMode(value);
              setState(() => darkMode = value);
            },
          )
        : Scaffold(
            body: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Card(
                    color: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(36),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: SizedBox(
                              width: 240,
                              height: 56,
                              child: ClipRect(
                                child: OverflowBox(
                                  maxWidth: 274,
                                  maxHeight: 92,
                                  child: Image.asset(
                                    'assets/donut_logo.png',
                                    width: 274,
                                    height: 92,
                                    fit: BoxFit.contain,
                                    semanticLabel: 'Donut logo',
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Admin Portal',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: donut.ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Sign in to manage your marketplace.',
                            style: TextStyle(color: donut.muted),
                          ),
                          const SizedBox(height: 28),
                          TextField(
                            controller: email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Admin email',
                            ),
                            onSubmitted: (_) => signIn(),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: password,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Password',
                            ),
                            onSubmitted: (_) => signIn(),
                          ),
                          if (error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              error!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ],
                          const SizedBox(height: 24),
                          FilledButton(
                            onPressed: busy ? null : signIn,
                            child: Text(busy ? 'Signing in…' : 'Sign In'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
  );
}
