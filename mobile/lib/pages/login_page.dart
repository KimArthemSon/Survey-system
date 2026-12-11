import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// ---------------------------------------------------------------------------
// Field Officer: login with token
//
// Flow: Landing page > Login with token > Dashboard.
// Invalid, revoked or deactivated tokens show a clear message (see
// _LoginError). The officer has no email or password.
//
// To try every state in the preview (demo only, see _verifyToken):
//   anything shorter than 8 characters ... "Invalid token"
//   a token containing REVOKED .......... "Token revoked"
//   a token containing DEACTIVATED ...... "Account deactivated"
//   a token containing OFFLINE .......... "No connection"
//   any other token ..................... success, opens /dashboard
// ---------------------------------------------------------------------------

const _appName = ['Survey', 'System']; // working name, one word per line

// Brand colors (same family as the client web app).
const _navy = Color(0xFF1E1B4B);
const _indigo = Color(0xFF312E81);
const _primary = Color(0xFF4F46E5);
const _cyan = Color(0xFF22D3EE);
const _green = Color(0xFF10B981);
const _red = Color(0xFFEF4444);
const _amber = Color(0xFFF59E0B);
const _ink = Color(0xFF111827);
const _muted = Color(0xFF4B5563);
const _line = Color(0xFFE5E7EF);

TextStyle _display({
  required double size,
  required Color color,
  FontWeight weight = FontWeight.w800,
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
}) {
  return GoogleFonts.inter(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
  );
}

// ---------------------------------------------------------------------------
// States
// ---------------------------------------------------------------------------

/// Why a login attempt did not work, with the message shown to the officer.
class _LoginError {
  const _LoginError(
    this.title,
    this.message,
    this.icon, {
    this.warning = false,
  });

  final String title;
  final String message;
  final IconData icon;

  /// A warning (amber) is not the officer's fault, like no connection.
  final bool warning;

  static const empty = _LoginError(
    'Token required',
    'Enter the access token your organization gave you.',
    Icons.info_outline_rounded,
  );
  static const invalid = _LoginError(
    'Invalid token',
    'Check the token and try again. Copying and pasting avoids typing mistakes.',
    Icons.error_outline_rounded,
  );
  static const revoked = _LoginError(
    'Token revoked',
    'Your organization revoked this token. Ask them to create a new one.',
    Icons.block_rounded,
  );
  static const deactivated = _LoginError(
    'Account deactivated',
    'Your field officer account is deactivated. Contact your organization.',
    Icons.person_off_rounded,
  );
  static const network = _LoginError(
    'No connection',
    'Connect to the internet to log in, then try again.',
    Icons.wifi_off_rounded,
    warning: true,
  );
}

enum _ButtonState { idle, loading, success }

// ---------------------------------------------------------------------------
// Page
// ---------------------------------------------------------------------------

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  // A short sideways shake on the field when a login fails.
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  bool _started = false;
  bool _reduceMotion = false;

  final _tokenController = TextEditingController();
  _LoginError? _error;
  _ButtonState _state = _ButtonState.idle;

  Animation<double> _iv(
    double begin,
    double end, [
    Curve curve = Curves.easeOutCubic,
  ]) => CurvedAnimation(
    parent: _intro,
    curve: Interval(begin, end, curve: curve),
  );

  // Timeline (fractions of the 2.8 s intro). The name letters use 0.00-0.42.
  late final Animation<double> _lineA = _iv(0.38, 0.52, Curves.easeInOut);
  late final Animation<double> _tagA = _iv(0.44, 0.58);
  late final Animation<double> _panelA = _iv(0.40, 0.66);
  late final Animation<double> _titleA = _iv(0.50, 0.68);
  late final Animation<double> _fieldA = _iv(0.58, 0.78);
  late final Animation<double> _buttonA = _iv(0.70, 0.90);
  late final Animation<double> _legalA = _iv(0.84, 1.00);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    _reduceMotion = MediaQuery.of(context).disableAnimations;
    if (_reduceMotion) {
      _intro.value = 1; // reduce motion: show the final state
    } else {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _shake.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  // ---- Actions ------------------------------------------------------------

  /// Checks the token.
  ///
  /// TODO: replace the demo rules with a call to the Laravel API. Return null
  /// when the token is valid, or the matching _LoginError when it is invalid,
  /// revoked, the officer is deactivated, or there is no connection. On
  /// success, save the session before returning.
  Future<_LoginError?> _verifyToken(String token) async {
    // DEMO ONLY: remove when the API is connected.
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    final t = token.toUpperCase();
    if (t.contains('OFFLINE')) return _LoginError.network;
    if (t.contains('REVOKED')) return _LoginError.revoked;
    if (t.contains('DEACTIVATED')) return _LoginError.deactivated;
    if (token.length < 8) return _LoginError.invalid;
    return null;
  }

  Future<void> _login() async {
    if (_state != _ButtonState.idle) return;

    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      _fail(_LoginError.empty);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _state = _ButtonState.loading;
    });

    final error = await _verifyToken(token);
    if (!mounted) return;

    if (error != null) {
      setState(() => _state = _ButtonState.idle);
      _fail(error);
      return;
    }

    setState(() => _state = _ButtonState.success);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/dashboard');
  }

  void _fail(_LoginError error) {
    setState(() => _error = error);
    HapticFeedback.mediumImpact();
    if (!_reduceMotion) _shake.forward(from: 0);
  }

  Future<void> _paste() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = (data?.text ?? '').replaceAll(RegExp(r'\s'), '');
      if (text.isEmpty) return;
      _tokenController.text = text;
      _tokenController.selection = TextSelection.collapsed(
        offset: text.length,
      );
      if (_error != null) setState(() => _error = null);
    } catch (_) {
      // Clipboard not available. The officer can still type the token.
    }
  }

  // ---- Layout -------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // When the keyboard is open, the big name collapses so the form stays
    // visible.
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_navy, _indigo, _primary],
              stops: [0, 0.55, 1],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: LayoutBuilder(
                  builder: (context, c) {
                    final content = Column(
                      mainAxisSize: keyboardOpen
                          ? MainAxisSize.min
                          : MainAxisSize.max,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (keyboardOpen)
                          _compactHero()
                        else
                          Expanded(child: _hero()),
                        _panel(context),
                      ],
                    );

                    return SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: keyboardOpen
                          ? content
                          : SizedBox(
                              // Very short screens scroll instead of
                              // overflowing.
                              height: math.max(c.maxHeight, 600),
                              child: content,
                            ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---- Hero: "Survey System", letter by letter ----------------------------

  Widget _hero() {
    final nameStyle = _display(
      size: 60,
      color: Colors.white,
      height: 1.0,
      letterSpacing: -2,
    );

    // Count all letters so the stagger runs across both words.
    final total = _appName.fold<int>(0, (n, w) => n + w.length);
    var offset = 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Screen readers hear "Survey System" once, not letter by letter.
          Semantics(
            header: true,
            label: _appName.join(' '),
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final word in _appName)
                    _LetterReveal(
                      text: word,
                      controller: _intro,
                      firstIndex: (offset += word.length) - word.length,
                      totalLetters: total,
                      style: nameStyle,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // A short line draws under the name.
          AnimatedBuilder(
            animation: _lineA,
            builder: (context, _) => Container(
              width: 56 * _lineA.value,
              height: 4,
              decoration: BoxDecoration(
                color: _cyan,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),

          _Reveal(
            animation: _tagA,
            dy: 10,
            child: Text(
              'Field Officer',
              style: _body(
                size: 16,
                weight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.75),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Small header used while the keyboard is open.
  Widget _compactHero() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 16, 28, 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            _appName.join(' '),
            style: _display(size: 26, color: Colors.white, letterSpacing: -0.8),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(
              'Field Officer',
              style: _body(
                size: 13,
                weight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.75),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---- Bottom panel: just the login -----------------------------------------

  Widget _panel(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final busy = _state != _ButtonState.idle;

    return AnimatedBuilder(
      animation: _panelA,
      builder: (context, child) => FractionalTranslation(
        translation: Offset(0, 1 - _panelA.value),
        child: child,
      ),
      child: Container(
        padding: EdgeInsets.fromLTRB(24, 28, 24, 12 + bottomInset),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 30,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Reveal(
              animation: _titleA,
              dy: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Log in',
                    style: _display(size: 28, color: _ink, letterSpacing: -0.8),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Enter the access token your organization gave you.',
                    style: _body(size: 14, color: _muted, height: 1.45),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Label + help link, then the token field.
            _Reveal(
              animation: _fieldA,
              dy: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ExcludeSemantics(
                          child: Text(
                            'Access token',
                            style: _body(
                              size: 13.5,
                              weight: FontWeight.w600,
                              color: _ink,
                            ),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _showTokenHelp(context),
                        style: TextButton.styleFrom(
                          foregroundColor: _primary,
                          minimumSize: const Size(48, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          textStyle: _body(size: 13, weight: FontWeight.w600),
                        ),
                        child: const Text('Where do I get a token?'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  _tokenField(enabled: !busy),
                  _banner(),
                ],
              ),
            ),
            const SizedBox(height: 18),

            _Reveal(
              animation: _buttonA,
              dy: 18,
              child: _PrimaryButton(
                label: 'Log in',
                state: _state,
                onTap: _login,
              ),
            ),
            const SizedBox(height: 6),

            _Reveal(
              animation: _legalA,
              dy: 8,
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _LinkButton(
                    label: 'Privacy Notice',
                    onTap: () => _showLegalSheet(context, 'Privacy Notice'),
                  ),
                  ExcludeSemantics(
                    child: Text('·', style: _body(size: 14, color: _muted)),
                  ),
                  _LinkButton(
                    label: 'Terms & Conditions',
                    onTap: () => _showLegalSheet(context, 'Terms & Conditions'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tokenField({required bool enabled}) {
    final hasError = _error != null && !_error!.warning;

    OutlineInputBorder border(Color color, [double width = 1.2]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) {
        final dx = math.sin(_shake.value * math.pi * 5) * 9 * (1 - _shake.value);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _tokenController,
        builder: (context, value, _) {
          return Semantics(
            label: 'Access token',
            textField: true,
            child: TextField(
              controller: _tokenController,
              enabled: enabled,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              enableSuggestions: false,
              // Pasted tokens often carry spaces or a line break.
              inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
              onSubmitted: (_) => _login(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              style: GoogleFonts.robotoMono(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: _ink,
                letterSpacing: 0.5,
              ),
              decoration: InputDecoration(
                hintText: 'Paste or type your token',
                hintStyle: _body(
                  size: 15,
                  color: _muted.withValues(alpha: 0.6),
                ),
                prefixIcon: Icon(
                  Icons.vpn_key_rounded,
                  color: hasError ? _red : _muted,
                ),
                suffixIcon: value.text.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: TextButton.icon(
                          onPressed: enabled ? _paste : null,
                          icon: const Icon(Icons.content_paste_rounded, size: 18),
                          label: const Text('Paste'),
                          style: TextButton.styleFrom(
                            foregroundColor: _primary,
                            textStyle: _body(
                              size: 13,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                    : IconButton(
                        tooltip: 'Clear',
                        onPressed: enabled
                            ? () {
                                _tokenController.clear();
                                if (_error != null) {
                                  setState(() => _error = null);
                                }
                              }
                            : null,
                        icon: const Icon(Icons.close_rounded, size: 20),
                        color: _muted,
                      ),
                filled: true,
                fillColor: const Color(0xFFF5F6FA),
                contentPadding: const EdgeInsets.symmetric(vertical: 18),
                border: border(_line),
                enabledBorder: border(hasError ? _red : _line),
                disabledBorder: border(_line),
                focusedBorder: border(hasError ? _red : _primary, 2),
              ),
            ),
          );
        },
      ),
    );
  }

  /// The message under the field. Screen readers announce it when it appears.
  Widget _banner() {
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: _error == null
            ? const SizedBox(width: double.infinity, key: ValueKey('none'))
            : Padding(
                key: ValueKey(_error),
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  liveRegion: true,
                  child: _ErrorBanner(error: _error!),
                ),
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Small building blocks
// ---------------------------------------------------------------------------

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.error});

  final _LoginError error;

  @override
  Widget build(BuildContext context) {
    final tint = error.warning ? _amber : _red;
    final dark = error.warning
        ? const Color(0xFF92400E)
        : const Color(0xFFB91C1C);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tint.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(error.icon, size: 20, color: dark),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  error.title,
                  style: _body(size: 13.5, weight: FontWeight.w700, color: dark),
                ),
                const SizedBox(height: 2),
                Text(
                  error.message,
                  style: _body(size: 12.5, color: dark, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows [text] one letter at a time. Each letter rises and fades in.
/// [firstIndex] and [totalLetters] spread the stagger across several words.
class _LetterReveal extends StatelessWidget {
  const _LetterReveal({
    required this.text,
    required this.controller,
    required this.firstIndex,
    required this.totalLetters,
    required this.style,
  });

  final String text;
  final Animation<double> controller;
  final int firstIndex;
  final int totalLetters;
  final TextStyle style;

  // All letters finish by this point of the intro.
  static const _end = 0.42;

  @override
  Widget build(BuildContext context) {
    final step = _end / (totalLetters + 3);

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < text.length; i++)
            _letter(text[i], firstIndex + i, step),
        ],
      ),
    );
  }

  Widget _letter(String char, int index, double step) {
    final start = index * step;
    final end = math.min(start + step * 4, _end);
    final v = Interval(
      start,
      end,
      curve: Curves.easeOutCubic,
    ).transform(controller.value);

    return Opacity(
      opacity: v,
      child: Transform.translate(
        offset: Offset(0, (1 - v) * 28),
        child: Text(char, style: style),
      ),
    );
  }
}

/// Fades a child in while it slides by [dy] pixels into place.
class _Reveal extends StatelessWidget {
  const _Reveal({required this.animation, required this.child, this.dy = 24});

  final Animation<double> animation;
  final Widget child;
  final double dy;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final v = animation.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, (1 - v) * dy),
            child: child,
          ),
        );
      },
    );
  }
}

/// Full-width pill button with three states: ready, verifying and verified.
/// It presses in slightly when tapped and ignores taps while verifying.
class _PrimaryButton extends StatefulWidget {
  const _PrimaryButton({
    required this.label,
    required this.state,
    required this.onTap,
  });

  final String label;
  final _ButtonState state;
  final VoidCallback onTap;

  @override
  State<_PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<_PrimaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final idle = widget.state == _ButtonState.idle;
    final success = widget.state == _ButtonState.success;

    final label = switch (widget.state) {
      _ButtonState.idle => widget.label,
      _ButtonState.loading => 'Verifying token…',
      _ButtonState.success => 'Verified',
    };

    final colors = success
        ? const [_green, Color(0xFF059669)]
        : const [_primary, _indigo];

    final Widget icon = switch (widget.state) {
      _ButtonState.idle => const SizedBox.shrink(key: ValueKey('none')),
      _ButtonState.loading => const SizedBox(
        key: ValueKey('spinner'),
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2.4,
          color: Colors.white,
        ),
      ),
      _ButtonState.success => const Icon(
        Icons.check_rounded,
        key: ValueKey('check'),
        color: Colors.white,
        size: 22,
      ),
    };

    return Semantics(
      button: true,
      enabled: idle,
      label: label,
      excludeSemantics: true,
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1,
        duration: const Duration(milliseconds: 120),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          height: 58,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(colors: colors),
            boxShadow: [
              BoxShadow(
                color: colors.first.withValues(alpha: 0.32),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: idle ? widget.onTap : null,
              onHighlightChanged: (v) => setState(() => _pressed = v),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    label,
                    style: _body(
                      size: 16,
                      weight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  if (!idle)
                    Positioned(
                      right: 9,
                      child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Center(key: ValueKey(widget.state), child: icon),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LinkButton extends StatelessWidget {
  const _LinkButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: _primary,
        minimumSize: const Size(48, 48), // recommended minimum tap target
        padding: const EdgeInsets.symmetric(horizontal: 12),
        textStyle: _body(size: 13, weight: FontWeight.w600),
      ),
      child: Text(label),
    );
  }
}

// ---------------------------------------------------------------------------
// Sheets
// ---------------------------------------------------------------------------

/// Officers cannot register, so this explains where the token comes from.
void _showTokenHelp(BuildContext context) {
  const steps = [
    'Your organization adds you as a field officer in the Survey System web '
        'app.',
    'They create an access token for you and give it to you.',
    'Paste the token here to log in. If it stops working, ask them for a new '
        'one.',
  ];

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.of(context).size.height * 0.85,
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Where do I get a token?',
              style: _display(size: 20, color: _ink, letterSpacing: -0.4),
            ),
            const SizedBox(height: 6),
            Text(
              'Field officers do not sign up. You log in with a token.',
              style: _body(size: 14, color: _muted, height: 1.45),
            ),
            const SizedBox(height: 18),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (var i = 0; i < steps.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _primary.withValues(alpha: 0.10),
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '${i + 1}',
                                style: _body(
                                  size: 13,
                                  weight: FontWeight.w700,
                                  color: _primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  steps[i],
                                  style: _body(
                                    size: 14,
                                    color: _ink,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(ctx),
                style: FilledButton.styleFrom(
                  backgroundColor: _primary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: _body(size: 15, weight: FontWeight.w600),
                ),
                child: const Text('Got it'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Privacy Notice and Terms & Conditions. The text scrolls.
/// TODO: replace the placeholder text when the organization supplies it.
void _showLegalSheet(BuildContext context, String title) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.of(context).size.height * 0.85,
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: _display(size: 20, color: _ink, letterSpacing: -0.4),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Text(
                  'This is placeholder text. The final text will be supplied '
                  'before the app is released.',
                  style: _body(size: 14, color: _muted, height: 1.55),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(ctx),
                style: FilledButton.styleFrom(
                  backgroundColor: _primary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: _body(size: 15, weight: FontWeight.w600),
                ),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}