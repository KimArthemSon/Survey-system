import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../core/config/api_config.dart';

// Same palette as the landing page.
const _primary = Color(0xFF4F46E5);
const _primaryDeep = Color(0xFF3730A3);
const _accent = Color(0xFF06B6D4);
const _ink = Color(0xFF111827);
const _muted = Color(0xFF6B7280);
const _bg = Color(0xFFF7F8FC);
const _border = Color(0xFFE2E5EF);
const _errorBg = Color(0xFFFEF2F2);
const _errorFg = Color(0xFFB91C1C);

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();

  // Secure storage for tokens and remembered email
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'auth_token';
  static const _userKey = 'auth_user';
  static const _rememberKey = 'remembered_email';

  late final AnimationController _entrance;
  late final AnimationController _float;
  late final AnimationController _shake;

  bool _hidePassword = true;
  bool _remember = true;
  bool _loading = false;
  String? _error;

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
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    _entrance.dispose();
    _float.dispose();
    _shake.dispose();
    super.dispose();
  }

  /// Helper to show a quick toast message
  void _toast(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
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

  /// Forgot Password Flow
  Future<void> _forgotPassword() async {
    final controller = TextEditingController(text: _email.text.trim());
    final sent = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Forgot password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Enter your email and we will send you a 6-digit reset code.',
              style: TextStyle(color: _muted, height: 1.5),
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
        body['message'] ?? (response.statusCode >= 400 ? 'Failed to send code.' : 'Code sent successfully.'),
        error: response.statusCode >= 400,
      );
    } on SocketException {
      if (mounted) _toast('Cannot reach the server.', error: true);
    } catch (e) {
      if (mounted) _toast('Unexpected error.', error: true);
    }
  }

  void _goHome() => Navigator.pushReplacementNamed(context, '/');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;

          if (wide) {
            return Row(
              children: [
                Expanded(
                  flex: 5,
                  child: _BrandPanel(
                    entrance: _entrance,
                    float: _float,
                    onLogoTap: _goHome,
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(48),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: _shaking(_buildForm(context, showLogo: false)),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          // Narrow / mobile layout: soft background and a floating card.
          return Stack(
            children: [
              _SoftBackground(float: _float),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 24,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: _goHome,
                              icon: const Icon(
                                Icons.arrow_back_rounded,
                                size: 18,
                              ),
                              label: const Text('Back to home'),
                              style: TextButton.styleFrom(
                                foregroundColor: _muted,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _Reveal(
                            controller: _entrance,
                            begin: 0,
                            end: 0.7,
                            offset: 40,
                            child: Container(
                              padding: const EdgeInsets.all(28),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: _primary.withValues(alpha: 0.14),
                                    blurRadius: 50,
                                    offset: const Offset(0, 24),
                                  ),
                                ],
                              ),
                              child: _shaking(
                                _buildForm(context, showLogo: true),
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
          );
        },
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
    final textTheme = Theme.of(context).textTheme;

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
            horizontal: 16,
            vertical: 18,
          ),
          floatingLabelStyle: const TextStyle(color: _primary),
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
                const SizedBox(height: 28),
              ],
              _Reveal(
                controller: _entrance,
                begin: 0.1,
                end: 0.5,
                child: Text(
                  'Welcome back',
                  style: textTheme.headlineMedium?.copyWith(
                    color: _ink,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _Reveal(
                controller: _entrance,
                begin: 0.15,
                end: 0.55,
                child: Text(
                  'Log in to manage your surveys and view responses.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: _muted,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 28),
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
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: _errorFg,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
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
              const SizedBox(height: 16),
              _Reveal(
                controller: _entrance,
                begin: 0.32,
                end: 0.72,
                child: TextFormField(
                  controller: _password,
                  focusNode: _passwordFocus,
                  enabled: !_loading,
                  obscureText: _hidePassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  onFieldSubmitted: (_) => _login(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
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
                  ),
                  validator: (v) =>
                      v == null || v.isEmpty ? 'Enter your password' : null,
                ),
              ),
              const SizedBox(height: 8),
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
                    const Text(
                      'Remember me',
                      style: TextStyle(color: _muted, fontSize: 14),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _loading ? null : _forgotPassword,
                      style: TextButton.styleFrom(foregroundColor: _primary),
                      child: const Text('Forgot password?'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _Reveal(
                controller: _entrance,
                begin: 0.5,
                end: 0.9,
                child: _GradientButton(
                  label: 'Log in',
                  loading: _loading,
                  onPressed: _login,
                ),
              ),
              const SizedBox(height: 20),
              _Reveal(
                controller: _entrance,
                begin: 0.55,
                end: 0.95,
                child: const _LegalNotice(),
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
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: dark ? _ink : Colors.white,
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
        height: 54,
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
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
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
  const _LegalNotice();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 13, height: 1.6, color: _muted);

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        const Text('By logging in, you agree to the', style: style),
        _LegalLink(
          label: 'Terms & Conditions',
          onTap: () => _showLegal(context, _terms),
        ),
        const Text('and', style: style),
        _LegalLink(
          label: 'Privacy Notice',
          onTap: () => _showLegal(context, _privacyNotice),
        ),
        const Text('.', style: style),
      ],
    );
  }
}

class _LegalLink extends StatelessWidget {
  const _LegalLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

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
              style: const TextStyle(
                fontSize: 13,
                height: 1.6,
                color: _primary,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: _primary,
              ),
            ),
            const SizedBox(width: 3),
            const Icon(Icons.open_in_new_rounded, size: 14, color: _primary),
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

/// Drifting gradient blobs behind the mobile layout.
class _SoftBackground extends StatelessWidget {
  const _SoftBackground({required this.float});
  final AnimationController float;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: float,
          builder: (context, _) {
            final v = Curves.easeInOut.transform(float.value);
            return Stack(
              children: [
                Positioned(
                  top: -140 + v * 30,
                  left: -120 + v * 20,
                  child: _blob(420, _primary, 0.3),
                ),
                Positioned(
                  bottom: -160 + v * 30,
                  right: -140 + v * 20,
                  child: _blob(440, _accent, 0.3),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Left-hand gradient panel shown on wide screens.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel({
    required this.entrance,
    required this.float,
    required this.onLogoTap,
  });

  final AnimationController entrance;
  final AnimationController float;
  final VoidCallback onLogoTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_primaryDeep, _primary, Color(0xFF0E7490)],
        ),
      ),
      child: Stack(
        children: [
          // Drifting light blobs.
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: float,
                builder: (context, _) {
                  final v = Curves.easeInOut.transform(float.value);
                  return Stack(
                    children: [
                      Positioned(
                        top: -100 + v * 40,
                        right: -120 + v * 30,
                        child: _blob(420, Colors.white, 0.18),
                      ),
                      Positioned(
                        bottom: -160 - v * 30,
                        left: -100 + v * 40,
                        child: _blob(460, _accent, 0.45),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(56),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Reveal(
                  controller: entrance,
                  begin: 0,
                  end: 0.4,
                  offset: -16,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: onLogoTap,
                      child: const _Logo(),
                    ),
                  ),
                ),
                const Spacer(),
                _Reveal(
                  controller: entrance,
                  begin: 0.2,
                  end: 0.9,
                  offset: 40,
                  child: _FloatingCards(entrance: entrance, float: float),
                ),
                const SizedBox(height: 48),
                _Reveal(
                  controller: entrance,
                  begin: 0.35,
                  end: 0.75,
                  child: Text(
                    'Ask the right questions.\nSee the answers clearly.',
                    style: textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _Reveal(
                  controller: entrance,
                  begin: 0.45,
                  end: 0.85,
                  child: Text(
                    'Build surveys, collect responses, and review results in one place.',
                    style: textTheme.bodyLarge?.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Two translucent cards that float gently on the brand panel.
class _FloatingCards extends StatelessWidget {
  const _FloatingCards({required this.entrance, required this.float});

  final AnimationController entrance;
  final AnimationController float;

  static const _bars = [0.4, 0.65, 0.5, 0.85, 0.6, 0.95];

  Widget _glass({required Widget child}) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.12),
          blurRadius: 40,
          offset: const Offset(0, 20),
        ),
      ],
    ),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 290,
      child: AnimatedBuilder(
        animation: float,
        builder: (context, _) {
          final v = Curves.easeInOut.transform(float.value);
          return Stack(
            children: [
              Positioned(
                left: 0,
                top: 0 + v * 12,
                width: 270,
                child: _glass(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Responses today',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        '248',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      AnimatedBuilder(
                        animation: entrance,
                        builder: (context, _) {
                          final t = Interval(
                            0.5,
                            1,
                            curve: Curves.easeOutBack,
                          ).transform(entrance.value);
                          return SizedBox(
                            height: 60,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                for (var i = 0; i < _bars.length; i++) ...[
                                  Expanded(
                                    child: Container(
                                      height: (60 * _bars[i] * t).clamp(
                                        0.0,
                                        60.0,
                                      ),
                                      decoration: BoxDecoration(
                                        color: i == 5
                                            ? Colors.white
                                            : Colors.white.withValues(
                                                alpha: 0.4,
                                              ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                  ),
                                  if (i != _bars.length - 1)
                                    const SizedBox(width: 6),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: 0,
                top: 130 - v * 12,
                width: 240,
                child: _glass(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Household Survey',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Text(
                            '82%',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 0.82),
                        duration: const Duration(milliseconds: 1800),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) => ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: value,
                            minHeight: 8,
                            color: Colors.white,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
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
    builder: (context) => Dialog(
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
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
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
              child: Scrollbar(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(28, 0, 28, 16),
                  shrinkWrap: true,
                  children: [
                    Text(
                      doc.intro,
                      style: const TextStyle(
                        fontSize: 14.5,
                        height: 1.6,
                        color: _muted,
                      ),
                    ),
                    for (final s in doc.sections) ...[
                      const SizedBox(height: 20),
                      Text(
                        s.heading,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        s.body,
                        style: const TextStyle(
                          fontSize: 14.5,
                          height: 1.6,
                          color: _muted,
                        ),
                      ),
                    ],
                  ],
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
    ),
  );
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