import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import '../../core/api_client.dart'; // ApiException
import '../../core/auth_service.dart';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../sticker_logo.dart';
part 'login_page_steps.dart';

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
  State<LoginPage> createState() => _LoginPageStepsState();
}

class _LoginPageState extends State<LoginPage> with TickerProviderStateMixin {
  // One form key per mode, so switching clears old validation messages.
  final _loginKey = GlobalKey<FormState>();
  final _registerKey = GlobalKey<FormState>();
  GlobalKey<FormState> get _formKey => _registerMode ? _registerKey : _loginKey;

  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  final _confirm = TextEditingController();
  final _confirmFocus = FocusNode();
  final _code = TextEditingController();
  final _orgName = TextEditingController();
  final _address = TextEditingController();
  final _contact = TextEditingController();
  bool _sendingCode = false;

  // verify-otp uses up the code, so keep the token in case register fails
  // and the person fixes something and tries again.
  String? _verificationToken;
  String? _verifiedEmail;

  // Secure storage for tokens and remembered email
  static const _storage = FlutterSecureStorage();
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
    _confirm.dispose();
    _confirmFocus.dispose();
    _code.dispose();
    _orgName.dispose();
    _address.dispose();
    _contact.dispose();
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

  /// POSTs JSON and returns the status code and decoded body.
  Future<(int, Map<String, dynamic>)> _post(
    String path,
    Map<String, dynamic> data,
  ) async {
    final res = await http
        .post(
          Uri.parse(ApiConfig.endpoint(path)),
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(data),
        )
        .timeout(const Duration(seconds: 15));

    Map<String, dynamic> body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      body = {'message': 'Unexpected server response (${res.statusCode}).'};
    }
    return (res.statusCode, body);
  }

  /// Laravel field errors if there are any, otherwise the message.
  String _messageFrom(Map<String, dynamic> body) {
    final errors = body['errors'];
    if (errors is Map && errors.isNotEmpty) {
      return errors.values
          .expand((e) => e is List ? e.map((x) => '$x') : ['$e'])
          .join(' ');
    }
    return body['message']?.toString() ?? 'Something went wrong.';
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = message;
    });
    _shake.forward(from: 0);
  }

  /// Logs in an admin or a client, then opens that role's dashboard.
  Future<void> _login() async {
    if (_loading) return;
    setState(() => _error = null);

    if (!_formKey.currentState!.validate()) {
      _shake.forward(from: 0);
      return;
    }

    setState(() => _loading = true);

    try {
      final auth = AuthService.instance;
      final user = await auth.login(
        _email.text,
        _password.text,
        remember: _remember, // checked = stay logged in on this device
      );
      if (!mounted) return;

      // Remember the email only. The password is never saved.
      try {
        if (_remember) {
          await _storage.write(key: _rememberKey, value: _email.text.trim());
        } else {
          await _storage.delete(key: _rememberKey);
        }
      } catch (_) {}

      if (!mounted) return;
      // admin -> /admin, client -> /dashboard
      Navigator.pushReplacementNamed(context, auth.homeRouteFor(user));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _loginMessage(e);
      });
      _shake.forward(from: 0);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Something went wrong. Please try again.';
      });
      _shake.forward(from: 0);
    }
  }

  /// The text shown in the red box.
  /// The API already sends the right words for a pending, rejected (with the
  /// reason) or deactivated account, so they are shown exactly as received.
  String _loginMessage(ApiException e) {
    if (e.statusCode == 429) {
      return 'Too many login attempts. Please wait before trying again.';
    }
    return e.message;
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

  /// Registration step 1: POST /api/send-otp emails a 6-digit code.
  Future<void> _sendCode() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Enter a valid email first.');
      return;
    }
    setState(() {
      _sendingCode = true;
      _error = null;
    });
    try {
      await ApiClient.instance.post('send-otp', body: {'email': email});
      if (mounted) _toast('Verification code sent to your email.');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = _apiMessage(e));
    } finally {
      if (mounted) setState(() => _sendingCode = false);
    }
  }

  Future<void> _register() async {
    if (_loading) return;
    setState(() => _error = null);

    if (!_formKey.currentState!.validate()) {
      _shake.forward(from: 0);
      return;
    }

    setState(() => _loading = true);
    final email = _email.text.trim();

    try {
      // Step 2: verify the code (skipped if already verified for this email).
      if (_verificationToken == null || _verifiedEmail != email) {
        final (status, body) = await _post('verify-otp', {
          'email': email,
          'code': _code.text.trim(),
        });
        if (status != 200 || body['success'] != true) {
          _fail(_messageFrom(body));
          return;
        }
        _verificationToken =
            (body['data'] as Map)['verification_token'] as String;
        _verifiedEmail = email;
      }

      // Step 3: create the organization and its account.
      final (status, body) = await _post('register', {
        'email': email,
        'verification_token': _verificationToken,
        'client_name': _orgName.text.trim(),
        if (_address.text.trim().isNotEmpty)
          'client_address': _address.text.trim(),
        if (_contact.text.trim().isNotEmpty)
          'client_contact': _contact.text.trim(),
        'password': _password.text,
        'password_confirmation': _confirm.text,
      });
      if (!mounted) return;

      if (status == 201 && body['success'] == true) {
        setState(() {
          _loading = false;
          _registerMode = false;
          _verificationToken = null;
          _verifiedEmail = null;
          for (final c in [
            _orgName,
            _address,
            _contact,
            _code,
            _password,
            _confirm,
          ]) {
            c.clear();
          }
        });
        _toast(_messageFrom(body)); // "...awaiting admin approval."
        return;
      }

      // The token expired (15 minutes): ask for a new code.
      if (status == 400) {
        _verificationToken = null;
        _verifiedEmail = null;
      }
      _fail(_messageFrom(body));
    } on TimeoutException {
      _fail('The server took too long to respond. Try again.');
    } catch (_) {
      _fail('Cannot reach the server. Check your internet or API URL.');
    }
  }

  /// Forgot password: opens the two-step popup.
  Future<void> _forgotPassword() async {
    final email = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Theme(
        data: _withFonts(Theme.of(context)),
        child: _ForgotPasswordDialog(email: _email.text.trim()),
      ),
    );
    if (email == null || !mounted) return;
    _email.text = email;
    _password.clear();
    _toast('Password reset. You can now log in.');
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
                    vertical: 8,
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
                              _registerMode ? 18 : (wide ? 28 : 24),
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
                      ? 'An admin will review it before you can log in.'
                      : 'Log in to manage surveys and view responses.',
                  textAlign: TextAlign.center,
                  style: _body(size: 14, color: _muted, height: 1.55),
                ),
              ),
              SizedBox(height: _registerMode ? 10 : 20),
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
                  controller: _orgName,
                  enabled: !_loading,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  style: _body(size: 14, color: _ink),
                  decoration: const InputDecoration(
                    labelText: 'Organization name',
                    prefixIcon: Icon(Icons.apartment_rounded),
                  ),
                  validator: (v) {
                    final value = v?.trim() ?? '';
                    if (value.isEmpty) return 'Enter your organization name';
                    if (value.length > 150) {
                      return 'Use 150 characters or fewer';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _address,
                  enabled: !_loading,
                  textInputAction: TextInputAction.next,
                  style: _body(size: 14, color: _ink),
                  decoration: const InputDecoration(
                    labelText: 'Address (optional)',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _contact,
                  enabled: !_loading,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  maxLength: 20,
                  style: _body(size: 14, color: _ink),
                  decoration: const InputDecoration(
                    labelText: 'Contact number (optional)',
                    prefixIcon: Icon(Icons.phone_outlined),
                    counterText: '',
                  ),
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
              if (_registerMode) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _code,
                  enabled: !_loading,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  style: _body(size: 14, color: _ink),
                  decoration: InputDecoration(
                    labelText: 'Verification code',
                    counterText: '',
                    prefixIcon: const Icon(Icons.pin_outlined),
                    suffixIcon: TextButton(
                      onPressed: (_loading || _sendingCode) ? null : _sendCode,
                      child: Text(_sendingCode ? 'Sending...' : 'Send code'),
                    ),
                  ),
                  validator: (v) {
                    final value = v?.trim() ?? '';
                    if (_verifiedEmail == _email.text.trim() &&
                        _verificationToken != null) {
                      return null; // already verified
                    }
                    if (!RegExp(r'^\d{6}$').hasMatch(value)) {
                      return 'Enter the 6-digit code';
                    }
                    return null;
                  },
                ),
              ],

              SizedBox(height: _registerMode ? 8 : 16),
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
                const SizedBox(height: 8),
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
              SizedBox(height: _registerMode ? 4 : 12),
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

String _apiMessage(ApiException e) {
  if (e.statusCode == 429) return 'Too many attempts. Please wait.';
  final fields = e.errors.values.expand((v) => v).join(' ');
  return fields.isNotEmpty ? fields : e.message;
}

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({required this.email});
  final String email;

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _email.text.trim();

    String? problem;
    if (!email.contains('@')) {
      problem = 'Enter a valid email.';
    } else if (_codeSent && _code.text.trim().length != 6) {
      problem = 'Enter the 6-digit code.';
    } else if (_codeSent && _password.text.length < 8) {
      problem = 'Use at least 8 characters.';
    } else if (_codeSent && _password.text != _confirm.text) {
      problem = 'Passwords do not match.';
    }

    setState(() => _error = problem);
    if (problem != null) return;
    setState(() => _busy = true);

    try {
      if (!_codeSent) {
        await ApiClient.instance.post(
          'forgot-password',
          body: {'email': email},
        );
        if (mounted) setState(() => _codeSent = true);
      } else {
        await ApiClient.instance.post(
          'reset-password',
          body: {
            'email': email,
            'code': _code.text.trim(),
            'password': _password.text,
            'password_confirmation': _confirm.text,
          },
        );
        if (mounted) Navigator.pop(context, email);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = _apiMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool secret = false,
    bool enabled = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextField(
        controller: controller,
        enabled: enabled && !_busy,
        obscureText: secret && _hide,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: secret
              ? IconButton(
                  tooltip: _hide ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _hide
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _hide = !_hide),
                )
              : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        _codeSent ? 'Reset password' : 'Forgot password',
        style: _display(size: 20),
      ),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _codeSent
                    ? 'If an account exists for this email, a 6-digit code '
                          'was sent to it.'
                    : 'Enter your email to get a 6-digit reset code.',
                style: _body(color: _muted, height: 1.5),
              ),
              _field(_email, 'Email', enabled: !_codeSent),
              if (_codeSent) ...[
                _field(_code, '6-digit code'),
                _field(_password, 'New password', secret: true),
                _field(_confirm, 'Confirm new password', secret: true),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, style: _body(color: _errorFg)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _primary),
          onPressed: _busy ? null : _submit,
          child: Text(
            _busy
                ? 'Please wait...'
                : (_codeSent ? 'Reset password' : 'Send code'),
          ),
        ),
      ],
    );
  }
}
