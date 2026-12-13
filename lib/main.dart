import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

part 'student.dart';
part 'listing.dart';
part 'admin.dart';

typedef RowData = Map<String, dynamic>;
const purple = Color(0xff634af0);
const pink = Color(0xffeb5282);
const lavender = Color(0xffeeebfd);
const surface = Color(0xfff5f5f9);
const field = Color(0xfff5f6f8);
const ink = Color(0xff202938);
const muted = Color(0xff697283);
const green = Color(0xff368349);
const categories = [
  'Books',
  'Electronics',
  'Stationery',
  'Bags',
  'Health and Beauty',
  'Womenswear',
  'Menswear',
  'Furniture',
  'Arts and crafts',
  'Home and kitchen',
  'Jewellery & watches',
  'Sporting goods',
  'Others',
];
const conditions = ['New', 'Used: Like New', 'Used: Good', 'Used: Fair'];
const cash = 'Cash on Meetup';
const wallet = 'TNG eWallet Transfer';
const campusDomain = '@student.tarc.edu.my';

void main() => runApp(const DonutApp());

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class Api {
  Api({http.Client Function()? createClient})
    : _createClient = createClient ?? http.Client.new;
  final http.Client Function() _createClient;
  String? token;
  VoidCallback? onSessionExpired;

  String get base {
    const configured = String.fromEnvironment('DONUT_API_URL');
    if (configured.isNotEmpty) return configured;
    final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
    return 'http://$host:8080/api';
  }

  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    final client = _createClient();
    try {
      final request = http.Request(method, Uri.parse('$base$path'));
      final sentToken = token;
      if (sentToken != null)
        request.headers['Authorization'] = 'Bearer $sentToken';
      if (data != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(data);
      }
      final response = await http.Response.fromStream(
        await client.send(request),
      ).timeout(const Duration(seconds: 20));
      final result = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 400) {
        if (response.statusCode == 401 &&
            sentToken != null &&
            token == sentToken) {
          token = null;
          onSessionExpired?.call();
        }
        final message = result is Map ? result['error'] : null;
        throw ApiException(
          message is String && message != 'Internal Server Error'
              ? message
              : 'The server could not complete the request.',
        );
      }
      return result;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        'Could not reach Donut. Check the server and try again.',
      );
    } finally {
      client.close();
    }
  }

  Future<List<RowData>> rows(String path) async => toRows(await call(path));
  Future<RowData> send(String path, [RowData? data]) async =>
      await call(path, method: 'POST', data: data) as RowData;
}

List<RowData> toRows(dynamic json) => (json as List).cast<RowData>();
String value(RowData row, String key) => row[key]?.toString() ?? '';
String initials(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((word) => word.isNotEmpty)
    .take(2)
    .map((word) => word.characters.first.toUpperCase())
    .join();
String rm(dynamic amount, {bool fixed = false}) {
  final number = num.tryParse(amount.toString()) ?? 0;
  return 'RM ${number.toStringAsFixed(fixed || number % 1 != 0 ? 2 : 0)}';
}

class DonutApp extends StatefulWidget {
  const DonutApp({super.key, this.api});
  final Api? api;

  @override
  State<DonutApp> createState() => _DonutAppState();
}

class _DonutAppState extends State<DonutApp> {
  late final Api api = widget.api ?? Api();
  final navigator = GlobalKey<NavigatorState>();
  RowData? user;
  String? sessionMessage;

  @override
  void initState() {
    super.initState();
    api.onSessionExpired = () {
      if (mounted) {
        navigator.currentState?.popUntil((route) => route.isFirst);
        setState(() {
          user = null;
          sessionMessage = 'Your session has ended. Please sign in again.';
        });
      }
    };
  }

  Future<void> logout() async {
    await api.send('/logout');
    if (!mounted) return;
    setState(() {
      api.token = null;
      user = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final admin = user?['role'] == 'ADMIN';
    final accent = admin ? pink : purple;
    return MaterialApp(
      navigatorKey: navigator,
      title: 'Donut',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: accent, primary: accent),
        scaffoldBackgroundColor: surface,
        appBarTheme: const AppBarTheme(
          backgroundColor: surface,
          surfaceTintColor: Colors.transparent,
          foregroundColor: ink,
          titleTextStyle: TextStyle(
            fontSize: 21,
            color: ink,
            fontWeight: FontWeight.w800,
          ),
        ),
        textTheme: ThemeData.light().textTheme.apply(
          bodyColor: ink,
          displayColor: ink,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: field,
          hintStyle: const TextStyle(color: Color(0xff969eac)),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(17),
            borderSide: BorderSide.none,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 52),
            backgroundColor: accent,
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        textButtonTheme: const TextButtonThemeData(
          style: ButtonStyle(
            overlayColor: WidgetStatePropertyAll(Colors.transparent),
          ),
        ),
        outlinedButtonTheme: const OutlinedButtonThemeData(
          style: ButtonStyle(
            overlayColor: WidgetStatePropertyAll(Colors.transparent),
          ),
        ),
      ),
      builder: (context, child) => ColoredBox(
        color: surface,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 550),
            child: child!,
          ),
        ),
      ),
      home: switch (user) {
        null => AuthScreen(
          api: api,
          initialMessage: sessionMessage,
          onLogin: (result) => setState(() {
            sessionMessage = null;
            api.token = result['token'] as String;
            user = result['user'] as RowData;
          }),
        ),
        final _ when admin => AdminHome(api: api, logout: logout),
        final account => StudentHome(api: api, user: account, logout: logout),
      },
    );
  }
}

class _AuthWavePainter extends CustomPainter {
  const _AuthWavePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final wave = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * .78)
      ..cubicTo(
        size.width * .89,
        size.height * 1.04,
        size.width * .82,
        size.height * .56,
        size.width * .67,
        size.height * .68,
      )
      ..cubicTo(
        size.width * .50,
        size.height * .83,
        size.width * .43,
        size.height * .80,
        size.width * .28,
        size.height * .65,
      )
      ..cubicTo(
        size.width * .14,
        size.height * .52,
        size.width * .07,
        size.height * .77,
        0,
        size.height * .80,
      )
      ..close();
    canvas.drawPath(wave, Paint()..color = const Color(0xffd9d1ff));
    final shine = Paint()
      ..color = const Color(0x99ffffff)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(size.width * .38, size.height * .70)
        ..quadraticBezierTo(
          size.width * .44,
          size.height * .75,
          size.width * .50,
          size.height * .70,
        ),
      shine,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width * .89, size.height * .79)
        ..quadraticBezierTo(
          size.width * .92,
          size.height * .85,
          size.width * .96,
          size.height * .85,
        ),
      shine,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.api,
    required this.onLogin,
    this.initialMessage,
  });
  final Api api;
  final ValueChanged<RowData> onLogin;
  final String? initialMessage;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  String mode = 'login';
  String? registrationId;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    error = widget.initialMessage;
  }

  @override
  void dispose() {
    for (final c in [name, email, password, code]) {
      c.dispose();
    }
    super.dispose();
  }

  void change(String next) => setState(() {
    mode = next;
    error = null;
  });

  String get campusEmail => '${email.text.trim()}$campusDomain';

  Widget campusEmailField() => TextField(
    controller: email,
    keyboardType: TextInputType.emailAddress,
    autocorrect: false,
    textCapitalization: TextCapitalization.none,
    inputFormatters: [
      TextInputFormatter.withFunction((oldValue, newValue) {
        final text = newValue.text;
        if (text.toLowerCase().endsWith(campusDomain)) {
          final local = text.substring(0, text.length - campusDomain.length);
          return TextEditingValue(
            text: local,
            selection: TextSelection.collapsed(offset: local.length),
          );
        }
        return newValue;
      }),
    ],
    decoration: const InputDecoration(
      hintText: 'Email username',
      suffixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
      suffixIcon: Padding(
        padding: EdgeInsets.only(right: 14),
        child: Text(campusDomain, style: TextStyle(color: muted, fontSize: 12)),
      ),
    ),
  );

  Future<void> submit({bool resend = false}) async {
    if (busy) return;
    final username = email.text.trim();
    if (username.isEmpty ||
        username.contains('@') ||
        username.contains(RegExp(r'\s'))) {
      setState(() => error = 'Enter the part of your campus email before @.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final account = {'email': campusEmail, 'password': password.text};
      if (resend) {
        await widget.api.send('/resend', {
          'email': campusEmail,
          'registrationId': registrationId,
        });
        if (mounted) notice(context, 'A new verification code was requested.');
      } else if (mode == 'register') {
        final registration = await widget.api.send('/register', {
          ...account,
          'name': name.text.trim(),
        });
        final id = registration['registrationId'];
        if (id is! String || id.isEmpty)
          throw const ApiException(
            'Could not start verification. Please try again.',
          );
        registrationId = id;
        code.clear();
        if (mounted) change('verify');
      } else if (mode == 'verify') {
        await widget.api.send('/verify', {
          'email': campusEmail,
          'registrationId': registrationId,
          'code': code.text.trim(),
        });
        if (mounted) {
          change('login');
          notice(context, 'Email verified. You can sign in.');
        }
      } else {
        final session = await widget.api.send('/login', account);
        if (session['verificationRequired'] == true) {
          final id = session['registrationId'];
          if (id is! String || id.isEmpty)
            throw const ApiException(
              'Could not start verification. Please try again.',
            );
          registrationId = id;
          code.clear();
          if (mounted) change('verify');
          return;
        }
        final signedInUser = session['user'] as RowData;
        if (signedInUser['role'] == 'ADMIN') {
          widget.api.token = session['token'] as String;
          try {
            await widget.api.send('/logout');
          } finally {
            widget.api.token = null;
          }
          throw const ApiException(
            'Please sign in through the Donut admin website.',
          );
        }
        if (mounted) widget.onLogin(session);
      }
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signingIn = mode == 'login';
    if (mode == 'verify') return verificationPage();
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          const Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 180,
            child: IgnorePointer(
              child: CustomPaint(painter: _AuthWavePainter()),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(25, 150, 25, 28),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 178).clamp(
                        0,
                        double.infinity,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: 180,
                            height: 44,
                            child: ClipRect(
                              child: OverflowBox(
                                maxWidth: 205,
                                maxHeight: 68,
                                child: Image.asset(
                                  'assets/donut_logo.png',
                                  width: 205,
                                  height: 68,
                                  fit: BoxFit.contain,
                                  semanticLabel: 'Donut',
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Heading(switch (mode) {
                          'register' => 'Create your account',
                          'verify' => 'Verify your email',
                          _ => 'Hi there!',
                        }, size: 31),
                        const SizedBox(height: 9),
                        Text(switch (mode) {
                          'register' => 'Sign up with your campus email',
                          'verify' => 'Enter the six-digit code sent to your campus email.',
                          _ => 'Sign in with your campus email',
                        }, style: const TextStyle(color: muted, fontSize: 16)),
                        const SizedBox(height: 28),
                        if (mode == 'register') ...[
                          input(name, 'Full Name'),
                          const SizedBox(height: 12),
                        ],
                        campusEmailField(),
                        const SizedBox(height: 12),
                        if (mode == 'verify') ...[
                          input(
                            code,
                            'Verification Code',
                            keyboard: TextInputType.number,
                          ),
                          const SizedBox(height: 12),
                        ],
                        input(password, 'Password', secret: true),
                        if (signingIn)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 36),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                overlayColor: Colors.transparent,
                              ),
                              onPressed: busy
                                  ? null
                                  : () => Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            ForgotPasswordPage(api: widget.api),
                                      ),
                                    ),
                              child: const Text(
                                'Forgot password?',
                                style: TextStyle(
                                  decoration: TextDecoration.underline,
                                  decorationColor: purple,
                                ),
                              ),
                            ),
                          ),
                        if (error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ],
                        SizedBox(height: signingIn ? 16 : 24),
                        PrimaryButton(switch (mode) {
                          'register' => 'Sign Up',
                          'verify' => 'Verify Email',
                          _ => 'Sign In',
                        }, busy ? null : () => submit()),
                        const SizedBox(height: 13),
                        if (mode == 'verify')
                          TextButton(
                            onPressed: busy ? null : () => submit(resend: true),
                            child: const Text('Resend code'),
                          ),
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => change(signingIn ? 'register' : 'login'),
                          style: signingIn
                              ? null
                              : const ButtonStyle(
                                  foregroundColor: WidgetStatePropertyAll(
                                    purple,
                                  ),
                                  backgroundColor: WidgetStatePropertyAll(
                                    Colors.white,
                                  ),
                                  overlayColor: WidgetStatePropertyAll(
                                    Colors.transparent,
                                  ),
                                ),
                          child: Text(
                            signingIn
                                ? "Don't have an account? Sign up"
                                : 'Back to Sign In',
                          ),
                        ),
                        if (signingIn)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          ContactAdminPage(api: widget.api),
                                    ),
                                  ),
                            child: const Text('Contact Admin'),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> resendCode() async {
    if (registrationId == null) {
      notice(context, 'Please sign up to request a verification code.');
      return;
    }
    await submit(resend: true);
  }

  Widget verificationPage() {
    final digits = code.text;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(25, 16, 25, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                tooltip: 'Back to Sign In',
                onPressed: busy ? null : () => change('login'),
                icon: const Icon(Icons.arrow_back, color: ink),
              ),
              const SizedBox(height: 38),
              const Heading('Verify your email', size: 30),
              const SizedBox(height: 10),
              Text(
                email.text.trim().isEmpty
                    ? 'Enter the six-digit code sent to your campus email.'
                    : 'Enter the six-digit code sent to $campusEmail',
                style: const TextStyle(
                  color: muted,
                  fontSize: 16,
                  height: 1.45,
                ),
              ),
              if (email.text.trim().isEmpty) ...[
                const SizedBox(height: 20),
                campusEmailField(),
              ],
              const SizedBox(height: 28),
              LayoutBuilder(
                builder: (context, constraints) {
                  final boxWidth = ((constraints.maxWidth - 40) / 6).clamp(
                    0.0,
                    54.0,
                  );
                  return Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: List.generate(6, (index) {
                          final active =
                              index == digits.length && digits.length < 6;
                          return Container(
                            width: boxWidth,
                            height: 58,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: field,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: active
                                    ? purple
                                    : const Color(0xffe0e2ea),
                                width: active ? 1.5 : 1,
                              ),
                            ),
                            child: Text(
                              index < digits.length ? digits[index] : '',
                              style: const TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w700,
                                color: ink,
                              ),
                            ),
                          );
                        }),
                      ),
                      Positioned.fill(
                        child: Opacity(
                          opacity: 0.01,
                          child: TextField(
                            controller: code,
                            keyboardType: TextInputType.number,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              if (error != null) ...[
                const SizedBox(height: 14),
                Text(error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 24),
              PrimaryButton(
                'Verify Email',
                busy || digits.length != 6 ? null : () => submit(),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: busy ? null : resendCode,
                child: const Text('Resend code'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ContactAdminPage extends StatefulWidget {
  const ContactAdminPage({
    super.key,
    required this.api,
    this.initialEmail = '',
  });
  final Api api;
  final String initialEmail;
  @override
  State<ContactAdminPage> createState() => _ContactAdminPageState();
}

class _ContactAdminPageState extends State<ContactAdminPage> {
  late final email = TextEditingController(text: widget.initialEmail);
  final subject = TextEditingController();
  final message = TextEditingController();
  final code = TextEditingController();
  String? verificationId, submittedEmail, error;
  dynamic ticketId;
  bool busy = false;
  @override
  void dispose() {
    email.dispose();
    subject.dispose();
    message.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> requestCode() async {
    if (busy) return;
    final raw = email.text.trim().toLowerCase();
    final address = raw.contains('@') ? raw : '$raw$campusDomain';
    if (raw.isEmpty ||
        !address.endsWith(campusDomain) ||
        address == campusDomain) {
      setState(() => error = 'Enter your campus email.');
      return;
    }
    if (subject.text.trim().isEmpty || message.text.trim().isEmpty) {
      setState(() => error = 'Enter a subject and describe your issue.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.send('/support/request-code', {
        'email': address,
      });
      if (mounted)
        setState(() {
          verificationId = value(result, 'verificationId');
          submittedEmail = address;
          code.clear();
        });
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.send('/support/tickets', {
        'email': submittedEmail,
        'verificationId': verificationId,
        'code': code.text.trim(),
        'subject': subject.text.trim(),
        'message': message.text.trim(),
      });
      if (mounted) setState(() => ticketId = result['id']);
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Contact Admin')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: ticketId != null
          ? [
              const Icon(Icons.check_circle_outline, color: green, size: 64),
              const SizedBox(height: 16),
              Text(
                'Request #$ticketId submitted',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'The administrator can reply to $submittedEmail.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              PrimaryButton('Done', () => Navigator.pop(context)),
            ]
          : [
              const Text(
                'Describe your issue. We will verify your campus email so the administrator can reply there.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: email,
                readOnly: verificationId != null,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textCapitalization: TextCapitalization.none,
                decoration: const InputDecoration(labelText: 'Campus email'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: subject,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Subject'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: message,
                maxLength: 2000,
                minLines: 4,
                maxLines: 7,
                decoration: const InputDecoration(
                  labelText: 'How can we help?',
                ),
              ),
              if (verificationId != null) ...[
                Text('Enter the verification code sent to $submittedEmail.'),
                const SizedBox(height: 12),
                TextField(
                  controller: code,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Verification code',
                  ),
                ),
              ],
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 16),
              PrimaryButton(
                verificationId == null
                    ? 'Send Verification Code'
                    : 'Submit Request',
                busy
                    ? null
                    : verificationId == null
                    ? requestCode
                    : submit,
              ),
              if (verificationId != null)
                TextButton(
                  onPressed: busy ? null : requestCode,
                  child: const Text('Send another code'),
                ),
              if (verificationId != null)
                TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          verificationId = null;
                          error = null;
                        }),
                  child: const Text('Use a different email'),
                ),
            ],
    ),
  );
}

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, required this.api});
  final Api api;
  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final email = TextEditingController();
  final code = TextEditingController();
  final password = TextEditingController();
  final confirmPassword = TextEditingController();
  String? resetId, submittedEmail, error;
  bool busy = false;
  @override
  void dispose() {
    email.dispose();
    code.dispose();
    password.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> requestCode() async {
    if (busy) return;
    final raw = email.text.trim().toLowerCase();
    final address = raw.contains('@') ? raw : '$raw$campusDomain';
    if (raw.isEmpty ||
        !address.endsWith(campusDomain) ||
        address == campusDomain) {
      setState(() => error = 'Enter your campus email.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.send('/password-reset/request', {
        'email': address,
      });
      if (mounted)
        setState(() {
          resetId = value(result, 'resetId');
          submittedEmail = address;
          code.clear();
        });
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> reset() async {
    if (busy) return;
    if (password.text.length < 8) {
      setState(() => error = 'Use at least 8 characters for your password.');
      return;
    }
    if (password.text != confirmPassword.text) {
      setState(() => error = 'Passwords do not match.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.send('/password-reset/confirm', {
        'email': submittedEmail,
        'resetId': resetId,
        'code': code.text.trim(),
        'newPassword': password.text,
      });
      if (mounted) {
        Navigator.pop(context);
        notice(context, 'Password updated. Please sign in.');
      }
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reset Password')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Enter your campus email. If the account is eligible, we will send a verification code.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: email,
          readOnly: resetId != null,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          textCapitalization: TextCapitalization.none,
          decoration: const InputDecoration(labelText: 'Campus email'),
        ),
        if (resetId != null) ...[
          const SizedBox(height: 12),
          TextField(
            controller: code,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: const InputDecoration(labelText: 'Verification code'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'New password'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: confirmPassword,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Confirm new password',
            ),
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error!, style: const TextStyle(color: Colors.red)),
        ],
        const SizedBox(height: 20),
        PrimaryButton(
          resetId == null ? 'Send Code' : 'Reset Password',
          busy
              ? null
              : resetId == null
              ? requestCode
              : reset,
        ),
        if (resetId != null)
          TextButton(
            onPressed: busy ? null : requestCode,
            child: const Text('Send another code'),
          ),
        if (resetId != null)
          TextButton(
            onPressed: busy
                ? null
                : () => setState(() {
                    resetId = null;
                    error = null;
                  }),
            child: const Text('Use a different email'),
          ),
      ],
    ),
  );
}

Widget input(
  TextEditingController controller,
  String label, {
  bool secret = false,
  int lines = 1,
  TextInputType? keyboard,
}) => TextField(
  controller: controller,
  obscureText: secret,
  maxLines: lines,
  keyboardType: keyboard,
  decoration: InputDecoration(hintText: label, semanticCounterText: label),
);

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.size = 19, this.color = ink});
  final String text;
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: color == ink && Theme.of(context).brightness == Brightness.dark
          ? Colors.white
          : color,
      fontSize: size,
      fontWeight: FontWeight.w800,
      height: 1.22,
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color = Colors.white,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color:
          color == Colors.white &&
              Theme.of(context).brightness == Brightness.dark
          ? const Color(0xff1b2634)
          : color,
      borderRadius: BorderRadius.circular(25),
      boxShadow: const [
        BoxShadow(
          color: Color(0x100e1525),
          offset: Offset(0, 2),
          blurRadius: 3,
        ),
      ],
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label, this.action, {super.key, this.icon});
  final String label;
  final VoidCallback? action;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: action,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 19), const SizedBox(width: 8)],
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    ),
  );
}

class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, this.color = purple});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({
    super.key,
    required this.future,
    required this.onRetry,
    required this.builder,
  });
  final Future<T> future;
  final VoidCallback onRetry;
  final Widget Function(T) builder;
  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(snapshot.error.toString(), textAlign: TextAlign.center),
                TextButton(onPressed: onRetry, child: const Text('Try again')),
              ],
            ),
          ),
        );
      }
      return builder(snapshot.data as T);
    },
  );
}

void notice(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

Future<bool> confirm(BuildContext context, String title, String body) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ) ??
    false;

class Empty extends StatelessWidget {
  const Empty(this.message, {super.key, this.icon = Icons.inbox_outlined});
  final String message;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(26),
    child: Column(
      children: [
        Icon(icon, size: 38, color: muted),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: muted),
        ),
      ],
    ),
  );
}

class BottomTabs extends StatelessWidget {
  const BottomTabs({
    super.key,
    required this.index,
    required this.select,
    this.add,
    this.admin = false,
  });
  final int index;
  final ValueChanged<int> select;
  final VoidCallback? add;
  final bool admin;
  @override
  Widget build(BuildContext context) {
    final tabs = admin
        ? [
            (Icons.pie_chart_rounded, 'Dashboard'),
            (Icons.groups_rounded, 'Users'),
            (Icons.list_alt_rounded, 'Listings'),
            (Icons.receipt_long_rounded, 'Activity'),
          ]
        : [
            (Icons.home_rounded, 'Home'),
            (Icons.assignment_rounded, 'Records'),
            (Icons.card_giftcard_rounded, 'Exchange'),
            (Icons.person_rounded, 'Profile'),
          ];
    final color = admin ? pink : purple;
    Widget tab(int i) => Expanded(
      child: InkWell(
        onTap: () => select(i),
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 58,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                tabs[i].$1,
                size: 24,
                color: i == index ? color : const Color(0xff9aa2af),
              ),
              const SizedBox(height: 4),
              Text(
                tabs[i].$2,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: i == index ? color : muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 3, 20, 12),
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        child: Row(
          children: [
            tab(0),
            tab(1),
            if (add != null)
              Expanded(
                child: Center(
                  heightFactor: 1,
                  child: IconButton.filled(
                    tooltip: 'New Listing',
                    iconSize: 27,
                    onPressed: add,
                    style: IconButton.styleFrom(
                      backgroundColor: purple,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.square(52),
                    ),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ),
              ),
            tab(2),
            tab(3),
          ],
        ),
      ),
    );
  }
}
