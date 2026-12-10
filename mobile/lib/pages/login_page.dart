import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// ---------------------------------------------------------------------------
// Field Officer: login page (mobile app), module F2. Opened from the splash.
//
// Text-only animation, played once when the page opens:
//   1. "Survey System" appears letter by letter (rises and fades in).
//   2. A short cyan line draws under it, then "Field Officer" fades in.
//   3. The white panel slides up and its text appears line by line,
//      then the token field, the "Log in" button and the legal links.
//
// No loop, so nothing keeps repainting after the intro (saves battery).
// If the device has "reduce motion" turned on, everything shows at once.
//
// Flow: Splash > Login with token > Dashboard. Privacy Notice and Terms &
// Conditions open as sheets from here.
// ---------------------------------------------------------------------------

const _appName = ['Survey', 'System']; // working name, one word per line

// Brand colors (same family as the client web app).
const _navy = Color(0xFF1E1B4B);
const _indigo = Color(0xFF312E81);
const _primary = Color(0xFF4F46E5);
const _cyan = Color(0xFF22D3EE);
const _ink = Color(0xFF111827);
const _muted = Color(0xFF4B5563);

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

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  bool _started = false;
  final _tokenController = TextEditingController();
  String? _tokenError;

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
  late final Animation<double> _head1A = _iv(0.50, 0.66);
  late final Animation<double> _head2A = _iv(0.55, 0.71);
  late final Animation<double> _subA = _iv(0.61, 0.77);
  late final List<Animation<double>> _featA = [
    _iv(0.66, 0.82),
    _iv(0.70, 0.86),
    _iv(0.74, 0.90),
  ];
  late final Animation<double> _buttonA = _iv(0.80, 0.96);
  late final Animation<double> _legalA = _iv(0.86, 1.00);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.of(context).disableAnimations) {
      _intro.value = 1; // reduce motion: show the final state
    } else {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  void _login() {
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      setState(() => _tokenError = 'Enter the token from your organization.');
      return;
    }
    setState(() => _tokenError = null);
    FocusScope.of(context).unfocus();
    // TODO: send the token to the Laravel API. On success, save the session
    // and open the dashboard. If the token is invalid, revoked or the officer
    // is deactivated, set _tokenError to the message the API returns.
    Navigator.of(context).pushReplacementNamed('/dashboard');
  }

  @override
  Widget build(BuildContext context) {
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
                  builder: (context, c) => SingleChildScrollView(
                    child: SizedBox(
                      // Very short screens scroll instead of overflowing.
                      height: math.max(c.maxHeight, 620),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: _hero()),
                          _panel(context),
                        ],
                      ),
                    ),
                  ),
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

  // ---- Bottom panel -------------------------------------------------------

  Widget _panel(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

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
              animation: _head1A,
              dy: 18,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Collect field data,',
                  style: _display(size: 26, color: _ink, letterSpacing: -0.8),
                ),
              ),
            ),
            _Reveal(
              animation: _head2A,
              dy: 18,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'even without a signal.',
                  style: _display(
                    size: 26,
                    color: _primary,
                    letterSpacing: -0.8,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _Reveal(
              animation: _subA,
              dy: 14,
              child: Text(
                'Log in with the token from your organization, complete '
                'interviews door to door, and sync when you are back online.',
                style: _body(size: 14, color: _muted, height: 1.5),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Reveal(
                    animation: _featA[0],
                    dy: 14,
                    child: const _Feature(
                      icon: Icons.vpn_key_rounded,
                      label: 'Token login',
                    ),
                  ),
                ),
                Expanded(
                  child: _Reveal(
                    animation: _featA[1],
                    dy: 14,
                    child: const _Feature(
                      icon: Icons.cloud_off_rounded,
                      label: 'Works offline',
                    ),
                  ),
                ),
                Expanded(
                  child: _Reveal(
                    animation: _featA[2],
                    dy: 14,
                    child: const _Feature(
                      icon: Icons.sync_rounded,
                      label: 'Syncs later',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _Reveal(
              animation: _buttonA,
              dy: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _tokenController,
                    textInputAction: TextInputAction.done,
                    autocorrect: false,
                    enableSuggestions: false,
                    onSubmitted: (_) => _login(),
                    onChanged: (_) {
                      if (_tokenError != null) {
                        setState(() => _tokenError = null);
                      }
                    },
                    style: _body(
                      size: 16,
                      weight: FontWeight.w600,
                      color: _ink,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Access token',
                      hintText: 'Paste or type your token',
                      errorText: _tokenError,
                      prefixIcon: const Icon(Icons.vpn_key_rounded),
                      filled: true,
                      fillColor: const Color(0xFFF5F6FA),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: _primary, width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _PrimaryButton(label: 'Log in', onTap: _login),
                ],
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
}

// ---------------------------------------------------------------------------
// Small building blocks
// ---------------------------------------------------------------------------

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

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: _primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: _primary, size: 22),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          textAlign: TextAlign.center,
          style: _body(
            size: 12.5,
            weight: FontWeight.w600,
            color: _ink,
            height: 1.3,
          ),
        ),
      ],
    );
  }
}

/// Full-width pill button that presses in slightly when tapped.
class _PrimaryButton extends StatefulWidget {
  const _PrimaryButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<_PrimaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1,
        duration: const Duration(milliseconds: 120),
        child: Container(
          height: 58,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(colors: [_primary, _indigo]),
            boxShadow: [
              BoxShadow(
                color: _primary.withValues(alpha: 0.32),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: widget.onTap,
              onHighlightChanged: (v) => setState(() => _pressed = v),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    widget.label,
                    style: _body(
                      size: 16,
                      weight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  Positioned(
                    right: 9,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 20,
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
                  color: const Color(0xFFE5E7EF),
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
