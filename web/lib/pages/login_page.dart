import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;

import '../core/config/api_config.dart';
import 'sticker_logo.dart';

// Same palette as the landing page.
const _primary = Color(0xFF4F46E5);
const _accent = Color(0xFF06B6D4);
const _ink = Color(0xFF111827);
// Darkened from 0xFF6B7280 for better contrast (matches the landing page).
const _muted = Color(0xFF4B5563);
const _bg = Color(0xFFF7F8FC);
const _border = Color(0xFFE2E5EF);
const _errorBg = Color(0xFFFEF2F2);
const _errorFg = Color(0xFFB91C1C);

// ------------------------------------------------------------- Typography
//
// Same two families as the landing page:
//  * Plus Jakarta Sans: headlines and titles
//  * Inter: body copy, inputs, links and buttons

TextStyle _display({
  required double size,
  FontWeight weight = FontWeight.w800,
  Color color = _ink,
  double height = 1.2,
  double letterSpacing = 0,
}) {
  return GoogleFonts.plusJakartaSans(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );
}

TextStyle _body({
  double size = 14,
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? height,
  double letterSpacing = 0,
}) {
  return GoogleFonts.inter(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );
}

/// Makes Inter the default font for everything under this theme
/// (inputs, snackbars, dialogs, buttons).
ThemeData _withFonts(ThemeData base) {
  // Built by hand (instead of GoogleFonts.interTextTheme) because that helper
  // returns a TextTheme type that clashes with Flutter's in some setups.
  TextStyle? inter(TextStyle? s) =>
      s == null ? null : GoogleFonts.inter(textStyle: s);

  final t = base.textTheme;
  return base.copyWith(
    textTheme: TextTheme(
      displayLarge: inter(t.displayLarge),
      displayMedium: inter(t.displayMedium),
      displaySmall: inter(t.displaySmall),
      headlineLarge: inter(t.headlineLarge),
      headlineMedium: inter(t.headlineMedium),
      headlineSmall: inter(t.headlineSmall),
      titleLarge: inter(t.titleLarge),
      titleMedium: inter(t.titleMedium),
      titleSmall: inter(t.titleSmall),
      bodyLarge: inter(t.bodyLarge),
      bodyMedium: inter(t.bodyMedium),
      bodySmall: inter(t.bodySmall),
      labelLarge: inter(t.labelLarge),
      labelMedium: inter(t.labelMedium),
      labelSmall: inter(t.labelSmall),
    ),
  );
}

/// Rates a password as Weak / Medium / Strong (null when empty).
///
/// Points: 8+ characters, upper AND lower case, a number, a symbol.
/// Under 8 characters is always Weak.
({String label, Color color})? _passwordStrength(String p) {
  if (p.isEmpty) return null;

  final points = [
    p.length >= 8,
    RegExp(r'[a-z]').hasMatch(p) && RegExp(r'[A-Z]').hasMatch(p),
    RegExp(r'\d').hasMatch(p),
    RegExp(r'[^A-Za-z0-9]').hasMatch(p),
  ].where((ok) => ok).length;

  if (p.length < 8 || points <= 2) {
    return (label: 'Weak', color: const Color(0xFFDC2626));
  }
  if (points == 3) {
    return (label: 'Medium', color: const Color(0xFFEA580C));
  }
  return (label: 'Strong', color: const Color(0xFF16A34A));
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with TickerProviderStateMixin {
  // One form key per mode, so switching clears old validation messages.
  final _loginKey = GlobalKey<FormState>();
  final _registerKey = GlobalKey<FormState>();
  GlobalKey<FormState> get _formKey => _registerMode ? _registerKey : _loginKey;

  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  final _name = TextEditingController();
  final _confirm = TextEditingController();
  final _confirmFocus = FocusNode();

  // Secure storage for tokens and remembered email
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'auth_token';
  static const _userKey = 'auth_user';
  static const _rememberKey = 'remembered_email';

  late final AnimationController _entrance;
  late final AnimationController _float;
  late final AnimationController _shake;

  bool _registerMode = false; // false = log in, true = create account
  bool _hidePassword = true;
  bool _hideConfirm = true;
  bool _remember = true;
  bool _loading = false;
  String? _error;

  // The strength label only shows while typing (see _onPasswordChanged).
  bool _showStrength = false;
  Timer? _strengthTimer;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward();
    _float = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat(reverse: true);
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    // Hide the strength label as soon as the password field loses focus.
    _passwordFocus.addListener(() {
      if (!_passwordFocus.hasFocus && _showStrength && mounted) {
        _strengthTimer?.cancel();
        setState(() => _showStrength = false);
      }
    });

    // Load saved email if "Remember me" was checked previously
    _loadRememberedEmail();
  }

  Future<void> _loadRememberedEmail() async {
    final saved = await _storage.read(key: _rememberKey);
    if (saved != null && saved.isNotEmpty && mounted) {
      setState(() {
        _email.text = saved;
        _remember = true;
      });
    }
  }

  @override
  void dispose() {
    _strengthTimer?.cancel();
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    _name.dispose();
    _confirm.dispose();
    _confirmFocus.dispose();
    _entrance.dispose();
    _float.dispose();
    _shake.dispose();
    super.dispose();
  }

  /// Shows the strength label while typing, then hides it again shortly
  /// after the person stops typing.
  void _onPasswordChanged(String value) {
    _strengthTimer?.cancel();
    setState(() => _showStrength = value.isNotEmpty);
    if (value.isEmpty) return;
    _strengthTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _showStrength = false);
    });
  }

  /// Helper to show a quick toast message
  void _toast(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text, style: _body(size: 14, color: Colors.white)),
        backgroundColor: error ? _errorFg : _primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  /// The real API Login function
  Future<void> _login() async {
    if (_loading) return;
    setState(() => _error = null);

    if (!_formKey.currentState!.validate()) {
      _shake.forward(from: 0);
      return;
    }

    setState(() => _loading = true);

    try {
      final response = await http
          .post(
            Uri.parse(ApiConfig.endpoint('login')),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'email': _email.text.trim(),
              'password': _password.text,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;

      Map<String, dynamic> body = {};
      try {
        body = jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        body = {'message': 'Unexpected server response.'};
      }

      // Success
      if (response.statusCode == 200 && body['success'] == true) {
        final data = body['data'] as Map<String, dynamic>;
        final token = data['token'] as String;
        final user = data['user'] as Map<String, dynamic>;

        // Save token and user data securely
        await _storage.write(key: _tokenKey, value: token);
        await _storage.write(key: _userKey, value: jsonEncode(user));

        // Save email if remember me is checked
        if (_remember) {
          await _storage.write(key: _rememberKey, value: _email.text.trim());
        } else {
          await _storage.delete(key: _rememberKey);
        }

        Navigator.pushReplacementNamed(context, '/dashboard');
        return;
      }

      // Handle specific Laravel uniform error messages
      String errorMsg = body['message'] ?? 'Something went wrong.';

      if (response.statusCode == 422 && body['errors'] is Map) {
        final fields = (body['errors'] as Map).values
            .expand((e) => e is List ? e.cast<String>() : [e.toString()])
            .join(' ');
        if (fields.isNotEmpty) errorMsg = fields;
      } else if (response.statusCode == 401) {
        errorMsg = 'Wrong email or password. Check both and try again.';
      } else if (response.statusCode == 403) {
        errorMsg = 'Your account is not approved yet. Please contact an admin.';
      } else if (response.statusCode == 429) {
        errorMsg = 'Too many login attempts. Please wait before trying again.';
      }

      setState(() {
        _loading = false;
        _error = errorMsg;
      });
      _shake.forward(from: 0);
    } on SocketException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Cannot reach the server. Check your internet or API URL.';
      });
      _shake.forward(from: 0);
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'The server took too long to respond. Try again.';
      });
      _shake.forward(from: 0);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unexpected error: $e';
      });
      _shake.forward(from: 0);
    }
  }

  /// Switch between the log in form and the create account form.
  void _switchMode() {
    if (_loading) return;
    setState(() {
      _registerMode = !_registerMode;
      _error = null;
      _password.clear();
      _confirm.clear();
      _hidePassword = true;
      _hideConfirm = true;
      _showStrength = false;
    });
  }

  /// Register API: POST /api/register
  /// Sends: name, email, password, password_confirmation.
  /// If your API needs more fields (for example phone or role), add them
  /// to the body map below.
  Future<void> _register() async {
    if (_loading) return;
    setState(() => _error = null);

    if (!_formKey.currentState!.validate()) {
      _shake.forward(from: 0);
      return;
    }

    setState(() => _loading = true);

    try {
      final response = await http
          .post(
            Uri.parse(ApiConfig.endpoint('register')),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'name': _name.text.trim(),
              'email': _email.text.trim(),
              'password': _password.text,
              'password_confirmation': _confirm.text,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;

      Map<String, dynamic> body = {};
      try {
        body = jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        body = {'message': 'Unexpected server response.'};
      }

      // Success: go back to the log in form (the email stays filled in).
      final ok = response.statusCode == 200 || response.statusCode == 201;
      if (ok && body['success'] != false) {
        setState(() {
          _loading = false;
          _registerMode = false;
          _error = null;
          _name.clear();
          _password.clear();
          _confirm.clear();
        });
        _toast(
          body['message']?.toString() ??
              'Account created. Please wait for an admin to approve it, '
                  'then log in.',
        );
        return;
      }

      String errorMsg = body['message']?.toString() ?? 'Something went wrong.';

      if (response.statusCode == 422 && body['errors'] is Map) {
        final fields = (body['errors'] as Map).values
            .expand((e) => e is List ? e.cast<String>() : [e.toString()])
            .join(' ');
        if (fields.isNotEmpty) errorMsg = fields;
      } else if (response.statusCode == 429) {
        errorMsg = 'Too many attempts. Please wait before trying again.';
      }

      setState(() {
        _loading = false;
        _error = errorMsg;
      });
      _shake.forward(from: 0);
    } on SocketException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Cannot reach the server. Check your internet or API URL.';
      });
      _shake.forward(from: 0);
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'The server took too long to respond. Try again.';
      });
      _shake.forward(from: 0);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unexpected error: $e';
      });
      _shake.forward(from: 0);
    }
  }

  /// Forgot Password Flow
  Future<void> _forgotPassword() async {
    final controller = TextEditingController(text: _email.text.trim());
    final sent = await showDialog<bool>(
      context: context,
      // This dialog is opened from above the page's Theme, so apply the
      // fonts here too.
      builder: (context) => Theme(
        data: _withFonts(Theme.of(context)),
        child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Forgot password',
            style: _display(size: 20, letterSpacing: -0.3),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Enter your email and we will send you a 6-digit reset code.',
                style: _body(size: 14, color: _muted, height: 1.55),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Send code'),
            ),
          ],
        ),
      ),
    );

    if (sent != true || !mounted) return;

    final email = controller.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      _toast('Enter a valid email first.', error: true);
      return;
    }

    try {
      final response = await http
          .post(
            Uri.parse(ApiConfig.endpoint('forgot-password')),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({'email': email}),
          )
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;

      Map<String, dynamic> body = {};
      try {
        body = jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {}

      _toast(
        body['message'] ??
            (response.statusCode >= 400
                ? 'Failed to send code.'
                : 'Code sent successfully.'),
        error: response.statusCode >= 400,
      );
    } on SocketException {
      if (mounted) _toast('Cannot reach the server.', error: true);
    } catch (e) {
      if (mounted) _toast('Unexpected error.', error: true);
    }
  }

  void _goHome() => Navigator.pushReplacementNamed(context, '/');

  // ---------------------------------------------------------------------
  // UI: centered login card on a soft background (all screen sizes).
  // ---------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 600;

    return Theme(
      data: _withFonts(Theme.of(context)),
      child: Scaffold(
        backgroundColor: _bg,
        body: Stack(
          children: [
            _SoftBackground(float: _float),
            // Logo pinned to the upper-left corner (tap to go home).
            Positioned.fill(
              child: SafeArea(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(wide ? 40 : 20, 20, 20, 0),
                    child: _Reveal(
                      controller: _entrance,
                      begin: 0,
                      end: 0.4,
                      offset: -16,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: _goHome,
                          child: const StickerLogo(size: 52),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Reveal(
                          controller: _entrance,
                          begin: 0,
                          end: 0.7,
                          offset: 40,
                          child: Container(
                            padding: EdgeInsets.all(
                              _registerMode ? 22 : (wide ? 28 : 24),
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: Colors.black.withValues(alpha: 0.05),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: _primary.withValues(alpha: 0.14),
                                  blurRadius: 60,
                                  offset: const Offset(0, 24),
                                ),
                              ],
                            ),
                            child: AnimatedSize(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut,
                              alignment: Alignment.topCenter,
                              child: _shaking(
                                _buildForm(context, showLogo: false),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Wiggles the form sideways when login fails.
  Widget _shaking(Widget child) {
    return AnimatedBuilder(
      animation: _shake,
      child: child,
      builder: (context, child) {
        final t = _shake.value;
        final dx = math.sin(t * math.pi * 5) * 10 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
    );
  }

  Widget _buildForm(BuildContext context, {required bool showLogo}) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );

    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: ColorScheme.fromSeed(seedColor: _primary),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFFAFBFE),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          labelStyle: _body(size: 14, color: _muted),
          floatingLabelStyle: _body(size: 14, color: _primary),
          errorStyle: _body(size: 12.5, color: _errorFg),
          prefixIconColor: WidgetStateColor.resolveWith(
            (states) =>
                states.contains(WidgetState.focused) ? _primary : _muted,
          ),
          border: border(_border),
          enabledBorder: border(_border),
          focusedBorder: border(_primary, 2),
          errorBorder: border(_errorFg),
          focusedErrorBorder: border(_errorFg, 2),
        ),
      ),
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showLogo) ...[
                _Reveal(
                  controller: _entrance,
                  begin: 0.1,
                  end: 0.5,
                  child: const Align(
                    alignment: Alignment.centerLeft,
                    child: _Logo(dark: true),
                  ),
                ),
                const SizedBox(height: 20),
              ],
              _Reveal(
                controller: _entrance,
                begin: 0.1,
                end: 0.5,
                child: Text(
                  _registerMode ? 'Create account' : 'Welcome back',
                  textAlign: TextAlign.center,
                  style: _display(size: 26, height: 1.2, letterSpacing: -0.7),
                ),
              ),
              const SizedBox(height: 8),
              _Reveal(
                controller: _entrance,
                begin: 0.15,
                end: 0.55,
                child: Text(
                  _registerMode
                      ? 'Sign up to get started. An admin must approve your '
                            'account before you can log in.'
                      : 'Log in to manage surveys and view responses.',
                  textAlign: TextAlign.center,
                  style: _body(size: 14, color: _muted, height: 1.55),
                ),
              ),
              SizedBox(height: _registerMode ? 14 : 20),
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: _error == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Semantics(
                          liveRegion: true,
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _errorBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _errorFg.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  size: 20,
                                  color: _errorFg,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: _body(
                                      size: 14,
                                      color: _errorFg,
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
              if (_registerMode) ...[
                TextFormField(
                  controller: _name,
                  enabled: !_loading,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  style: _body(size: 14, color: _ink),
                  decoration: const InputDecoration(
                    labelText: 'Full name',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  validator: (v) => (v?.trim().isEmpty ?? true)
                      ? 'Enter your full name'
                      : null,
                ),
                const SizedBox(height: 12),
              ],
              _Reveal(
                controller: _entrance,
                begin: 0.25,
                end: 0.65,
                child: TextFormField(
                  controller: _email,
                  enabled: !_loading,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  style: _body(size: 14, color: _ink),
                  onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                  validator: (v) {
                    final value = v?.trim() ?? '';
                    if (value.isEmpty) return 'Enter your email';
                    if (!value.contains('@')) return 'Enter a valid email';
                    return null;
                  },
                ),
              ),
              SizedBox(height: _registerMode ? 12 : 16),
              _Reveal(
                controller: _entrance,
                begin: 0.32,
                end: 0.72,
                child: TextFormField(
                  controller: _password,
                  focusNode: _passwordFocus,
                  enabled: !_loading,
                  obscureText: _hidePassword,
                  textInputAction: _registerMode
                      ? TextInputAction.next
                      : TextInputAction.done,
                  autofillHints: [
                    _registerMode
                        ? AutofillHints.newPassword
                        : AutofillHints.password,
                  ],
                  style: _body(size: 14, color: _ink),
                  onChanged: _registerMode ? _onPasswordChanged : null,
                  onFieldSubmitted: (_) =>
                      _registerMode ? _confirmFocus.requestFocus() : _login(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_registerMode)
                          Builder(
                            builder: (context) {
                              final strength = _showStrength
                                  ? _passwordStrength(_password.text)
                                  : null;
                              return AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                child: strength == null
                                    ? const SizedBox.shrink(
                                        key: ValueKey('none'),
                                      )
                                    : Text(
                                        strength.label,
                                        key: ValueKey(strength.label),
                                        style: _body(
                                          size: 12.5,
                                          weight: FontWeight.w600,
                                          color: strength.color,
                                        ),
                                      ),
                              );
                            },
                          ),
                        IconButton(
                          tooltip: _hidePassword
                              ? 'Show password'
                              : 'Hide password',
                          icon: Icon(
                            _hidePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () =>
                              setState(() => _hidePassword = !_hidePassword),
                        ),
                      ],
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Enter your password';
                    if (_registerMode && v.length < 8) {
                      return 'Use at least 8 characters';
                    }
                    return null;
                  },
                ),
              ),
              if (_registerMode) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirm,
                  focusNode: _confirmFocus,
                  enabled: !_loading,
                  obscureText: _hideConfirm,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  style: _body(size: 14, color: _ink),
                  onFieldSubmitted: (_) => _register(),
                  decoration: InputDecoration(
                    labelText: 'Confirm password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      tooltip: _hideConfirm ? 'Show password' : 'Hide password',
                      icon: Icon(
                        _hideConfirm
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () =>
                          setState(() => _hideConfirm = !_hideConfirm),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Confirm your password';
                    if (v != _password.text) return 'Passwords do not match';
                    return null;
                  },
                ),
              ],
              SizedBox(height: _registerMode ? 4 : 8),
              if (!_registerMode)
                _Reveal(
                  controller: _entrance,
                  begin: 0.4,
                  end: 0.8,
                  child: Row(
                    children: [
                      Checkbox(
                        value: _remember,
                        activeColor: _primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                        onChanged: _loading
                            ? null
                            : (v) => setState(() => _remember = v ?? false),
                      ),
                      Text(
                        'Remember me',
                        style: _body(size: 13.5, color: _muted),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: _loading ? null : _forgotPassword,
                        style: TextButton.styleFrom(
                          foregroundColor: _primary,
                          textStyle: _body(size: 14, weight: FontWeight.w500),
                        ),
                        child: const Text('Forgot password?'),
                      ),
                    ],
                  ),
                ),
              SizedBox(height: _registerMode ? 10 : 12),
              _Reveal(
                controller: _entrance,
                begin: 0.5,
                end: 0.9,
                child: _GradientButton(
                  label: _registerMode ? 'Create account' : 'Log in',
                  loading: _loading,
                  onPressed: _registerMode ? _register : _login,
                ),
              ),
              SizedBox(height: _registerMode ? 8 : 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _registerMode
                        ? 'Already have an account?'
                        : "Don't have an account?",
                    style: _body(size: 14, color: _muted),
                  ),
                  TextButton(
                    onPressed: _loading ? null : _switchMode,
                    style: TextButton.styleFrom(
                      foregroundColor: _primary,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 36),
                      textStyle: _body(size: 14, weight: FontWeight.w600),
                    ),
                    child: Text(_registerMode ? 'Log in' : 'Register'),
                  ),
                ],
              ),
              SizedBox(height: _registerMode ? 4 : 8),
              _Reveal(
                controller: _entrance,
                begin: 0.55,
                end: 0.95,
                child: _LegalNotice(
                  action: _registerMode ? 'creating an account' : 'logging in',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fades and slides a child in during part of the entrance animation.
class _Reveal extends StatelessWidget {
  const _Reveal({
    required this.controller,
    required this.begin,
    required this.end,
    required this.child,
    this.offset = 24,
  });

  final AnimationController controller;
  final double begin;
  final double end;
  final double offset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      child: child,
      builder: (context, child) {
        final t = Interval(
          begin,
          end,
          curve: Curves.easeOutCubic,
        ).transform(controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * offset),
            child: child,
          ),
        );
      },
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({this.dark = false});

  /// dark = dark text (for light backgrounds), otherwise white text.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            gradient: dark
                ? const LinearGradient(colors: [_primary, _accent])
                : null,
            color: dark ? null : Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.assignment_turned_in_rounded,
            color: Colors.white,
            size: 20,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'Survey System',
          style: _display(
            size: 18,
            color: dark ? _ink : Colors.white,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }
}

/// Primary button with a gradient and a loading spinner.
class _GradientButton extends StatefulWidget {
  const _GradientButton({
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final bool loading;
  final VoidCallback onPressed;

  @override
  State<_GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<_GradientButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.loading;

    return MouseRegion(
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 48,
        transform: Matrix4.translationValues(
          0,
          _hovered && !disabled ? -2 : 0,
          0,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: disabled
                ? [
                    _primary.withValues(alpha: 0.6),
                    _accent.withValues(alpha: 0.6),
                  ]
                : const [_primary, _accent],
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: _primary.withValues(
                alpha: _hovered && !disabled ? 0.4 : 0.22,
              ),
              blurRadius: _hovered && !disabled ? 26 : 16,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: disabled ? null : widget.onPressed,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: widget.loading
                    ? const SizedBox(
                        key: ValueKey('loading'),
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Row(
                        key: const ValueKey('label'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.label,
                            style: _body(
                              size: 15,
                              weight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "By logging in, you agree to the Terms & Conditions and Privacy Notice."
/// Each link opens its text in a popup.
class _LegalNotice extends StatelessWidget {
  const _LegalNotice({required this.action});

  /// "logging in" or "creating an account"
  final String action;

  @override
  Widget build(BuildContext context) {
    final style = _body(size: 12.5, height: 1.6, color: _muted);

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        Text('By $action, you agree to the', style: style),
        _LegalLink(
          label: 'Terms & Conditions',
          onTap: () => _showLegal(context, _terms),
        ),
        Text('and', style: style),
        _LegalLink(
          label: 'Privacy Notice',
          trailing: '.',
          onTap: () => _showLegal(context, _privacyNotice),
        ),
      ],
    );
  }
}

class _LegalLink extends StatelessWidget {
  const _LegalLink({
    required this.label,
    required this.onTap,
    this.trailing = '',
  });

  final String label;
  final VoidCallback onTap;

  /// Text drawn right after the icon (no gap), such as a period.
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style:
                  _body(
                    size: 12.5,
                    height: 1.6,
                    color: _primary,
                    weight: FontWeight.w600,
                  ).copyWith(
                    decoration: TextDecoration.underline,
                    decorationColor: _primary,
                  ),
            ),
            const SizedBox(width: 3),
            const Icon(Icons.open_in_new_rounded, size: 13, color: _primary),
            if (trailing.isNotEmpty)
              Text(
                trailing,
                style: _body(size: 12.5, height: 1.6, color: _muted),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _blob(double size, Color color, double alpha) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    gradient: RadialGradient(
      colors: [
        color.withValues(alpha: alpha),
        color.withValues(alpha: 0),
      ],
    ),
  ),
);

/// Light gradient + drifting color glows + a faint dot grid.
class _SoftBackground extends StatelessWidget {
  const _SoftBackground({required this.float});
  final AnimationController float;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          children: [
            // Base: very light indigo -> neutral -> very light cyan.
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFEEF0FF), _bg, Color(0xFFE6F8FC)],
                  ),
                ),
              ),
            ),
            // Faint dot grid for texture.
            const Positioned.fill(
              child: CustomPaint(painter: _DotGridPainter()),
            ),
            // Slowly drifting glows.
            AnimatedBuilder(
              animation: float,
              builder: (context, _) {
                final v = Curves.easeInOut.transform(float.value);
                return Stack(
                  children: [
                    Positioned(
                      top: -160 + v * 30,
                      left: -140 + v * 20,
                      child: _blob(520, _primary, 0.28),
                    ),
                    Positioned(
                      bottom: -180 + v * 30,
                      right: -160 + v * 20,
                      child: _blob(540, _accent, 0.28),
                    ),
                    Positioned(
                      bottom: 80 - v * 20,
                      left: -120,
                      child: _blob(320, _primary, 0.12),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  const _DotGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = _primary.withValues(alpha: 0.08);
    const gap = 28.0;
    for (double x = gap / 2; x < size.width; x += gap) {
      for (double y = gap / 2; y < size.height; y += gap) {
        canvas.drawCircle(Offset(x, y), 1.2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// Privacy Notice and Terms & Conditions
// ---------------------------------------------------------------------------

class _LegalSection {
  const _LegalSection(this.heading, this.body);
  final String heading;
  final String body;
}

class _LegalDoc {
  const _LegalDoc({
    required this.title,
    required this.intro,
    required this.sections,
  });
  final String title;
  final String intro;
  final List<_LegalSection> sections;
}

void _showLegal(BuildContext context, _LegalDoc doc) {
  showDialog<void>(
    context: context,
    builder: (context) => _LegalDialog(doc: doc),
  );
}

class _LegalDialog extends StatefulWidget {
  const _LegalDialog({required this.doc});

  final _LegalDoc doc;

  @override
  State<_LegalDialog> createState() => _LegalDialogState();
}

class _LegalDialogState extends State<_LegalDialog> {
  // One controller shared by the list and the scrollbar, so the scrollbar
  // thumb can be grabbed and dragged with the mouse.
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.doc;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 20, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      doc.title,
                      style: _display(size: 22, letterSpacing: -0.4),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(height: 24),
            Flexible(
              // Hides the automatic scrollbar so only ours shows. Flutter's
              // default already keeps the mouse from dragging the text, so the
              // scrollbar thumb can be grabbed. Wheel scrolling still works.
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context)
                    .copyWith(scrollbars: false),
                child: ScrollbarTheme(
                  data: ScrollbarThemeData(
                    thickness: const WidgetStatePropertyAll(10),
                    radius: const Radius.circular(8),
                    thumbColor: WidgetStatePropertyAll(
                      _muted.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Scrollbar(
                    controller: _scroll,
                    thumbVisibility: true,
                    interactive: true,
                    child: ListView(
                      controller: _scroll,
                      // Right padding is larger so text never sits under
                      // the scrollbar thumb.
                      padding: const EdgeInsets.fromLTRB(28, 0, 24, 16),
                      shrinkWrap: true,
                      children: [
                        Text(
                          doc.intro,
                          style: _body(size: 14.5, height: 1.65, color: _muted),
                        ),
                        for (final s in doc.sections) ...[
                          const SizedBox(height: 20),
                          Text(
                            s.heading,
                            style: _display(
                              size: 16,
                              weight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            s.body,
                            style: _body(
                              size: 14.5,
                              height: 1.65,
                              color: _muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 8, 28, 24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: _primary,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: _body(size: 15, weight: FontWeight.w600),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('I understand'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _privacyNotice = _LegalDoc(
  title: 'Privacy Notice',
  intro:
      'This notice explains how Survey System collects, uses, and protects '
      'personal information from administrators, field officers, and survey '
      'respondents.',
  sections: [
    _LegalSection(
      '1. Information we collect',
      'Admin and field officer accounts: name, email address, password '
          '(stored in protected form), role, and account status.\n\n'
          'Survey respondents: the answers submitted through a survey web '
          'link or QR code, or collected by a field officer. Depending on the '
          'survey, answers may include personal information.\n\n'
          'System activity: survey assignments, submission times, and '
          'records used for operation reports.',
    ),
    _LegalSection(
      '2. Why we collect it',
      'To create, publish, and manage surveys; to assign surveys to field '
          'officers; to collect and review responses; to approve or reject '
          'field officer accounts; and to generate survey and operation '
          'reports.',
    ),
    _LegalSection(
      '3. Who can see your information',
      'Administrators can view surveys, responses, field officer accounts, '
          'and reports. Field officers can only see the surveys assigned to '
          'them and the responses they collect. Respondents can only see '
          'the survey they are answering.',
    ),
    _LegalSection(
      '4. Sharing',
      'We do not sell personal information. It is shared only with service '
          'providers that help run the system, or when required by law.',
    ),
    _LegalSection(
      '5. How long we keep it',
      'Information is kept only as long as needed for the purpose of the '
          'survey, or as required by law, then it is deleted or anonymized.',
    ),
    _LegalSection(
      '6. How we protect it',
      'Access is limited by role, passwords are protected, and data is '
          'transmitted over secure connections. No system is completely '
          'secure, but we work to reduce the risk of loss or misuse.',
    ),
    _LegalSection(
      '7. Your rights',
      'Under the Data Privacy Act of 2012 (Republic Act No. 10173), you may '
          'ask to access, correct, or delete your personal information, '
          'object to its processing, and file a complaint with the National '
          'Privacy Commission.',
    ),
    _LegalSection(
      '8. Contact us',
      'For privacy questions or requests, contact: '
          'privacy@yourorganization.com',
    ),
  ],
);

const _terms = _LegalDoc(
  title: 'Terms & Conditions',
  intro:
      'By using Survey System, you agree to these terms. If you do not '
      'agree, please do not use the system.',
  sections: [
    _LegalSection(
      '1. Accounts and roles',
      'The system has administrators and field officers. Field officers '
          'must be accepted by an administrator before they can log in, and '
          'an administrator may reject or deactivate an account. Keep your '
          'login details private. You are responsible for activity under '
          'your account.',
    ),
    _LegalSection(
      '2. Creating and publishing surveys',
      'Administrators are responsible for the content of the surveys they '
          'create and publish, and for having a lawful reason to collect '
          'the information they ask for. Published surveys can be shared '
          'through a web link or QR code.',
    ),
    _LegalSection(
      '3. Field officers',
      'Field officers may only collect responses for surveys assigned to '
          'them. They must record answers honestly and must not share or '
          'misuse the information they collect.',
    ),
    _LegalSection(
      '4. Respondents',
      'Answering a survey is voluntary. Please give accurate answers and '
          'read the Privacy Notice before you submit. Submitting a survey '
          'means you agree that your answers will be used as described in '
          'the Privacy Notice.',
    ),
    _LegalSection(
      '5. Acceptable use',
      'Do not use the system for anything unlawful, misleading, or '
          'harmful. Do not try to access data or accounts that are not '
          'yours, interfere with the system, or submit false or repeated '
          'responses on purpose.',
    ),
    _LegalSection(
      '6. Reports and data',
      'Reports are generated from the responses collected. Administrators '
          'are responsible for keeping reports and any exported data '
          'secure and for sharing them only with authorized people.',
    ),
    _LegalSection(
      '7. Suspension',
      'We may suspend or remove accounts or surveys that break these '
          'terms or put the system or other people at risk.',
    ),
    _LegalSection(
      '8. Changes to these terms',
      'We may update these terms from time to time. Continued use of the '
          'system means you accept the updated terms.',
    ),
    _LegalSection(
      '9. Contact us',
      'For questions about these terms, contact: '
          'support@yourorganization.com',
    ),
  ],
);
