import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'login_page.dart';

// ---------------------------------------------------------------------------
// Field Officer: landing page (splash), shown when the app opens.
//
//   1. "SURVEY SYSTEM" fades in while its letters draw closer together.
//   2. The tagline fades in below it.
//   3. After a short pause, the login page is revealed by a curved white
//      wave rising from the bottom.
//
// Tapping anywhere skips straight to login. With "reduce motion" on, the
// text shows at once and the login page fades in.
// ---------------------------------------------------------------------------

const _appName = 'Survey System'; // working name
const _tagline = 'Every voice counted, door to door.';

const _navy = Color(0xFF1E1B4B);

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  late final Animation<double> _nameA = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.0, 0.65, curve: Curves.easeOutCubic),
  );
  late final Animation<double> _tagA = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.45, 1.0, curve: Curves.easeOut),
  );

  bool _started = false;
  bool _reduceMotion = false;
  bool _leaving = false;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    _reduceMotion = MediaQuery.of(context).disableAnimations;
    if (_reduceMotion) {
      _c.value = 1;
      _timer = Timer(const Duration(milliseconds: 1200), _goToLogin);
    } else {
      // Animate in, hold so it can be read, then go to login.
      _c.forward().whenComplete(() {
        _timer = Timer(const Duration(milliseconds: 1100), _goToLogin);
      });
    }
  }

  void _goToLogin() {
    if (!mounted || _leaving) return;
    _leaving = true;
    _timer?.cancel();
    Navigator.of(context).pushReplacement(
      _WaveRevealRoute(page: const LoginPage(), reduceMotion: _reduceMotion),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _navy,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _goToLogin,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(
                      opacity: _nameA.value,
                      child: Text(
                        _appName.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 10 - 8 * _nameA.value,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Opacity(
                      opacity: _tagA.value,
                      child: Text(
                        _tagline,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: Colors.white70,
                        ),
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

// ---------------------------------------------------------------------------
// Transition: the next page is revealed by a curved wave rising from the
// bottom, like the sample video.
// ---------------------------------------------------------------------------

class _WaveRevealRoute extends PageRouteBuilder<void> {
  _WaveRevealRoute({required Widget page, required bool reduceMotion})
    : super(
        transitionDuration: Duration(milliseconds: reduceMotion ? 250 : 900),
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, animation, _, child) {
          if (reduceMotion) {
            return FadeTransition(opacity: animation, child: child);
          }
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeInOutCubic,
          );
          return AnimatedBuilder(
            animation: curved,
            child: child,
            builder: (context, child) =>
                ClipPath(clipper: _WaveClipper(curved.value), child: child),
          );
        },
      );
}

class _WaveClipper extends CustomClipper<Path> {
  _WaveClipper(this.t);

  final double t; // 0 = hidden, 1 = fully shown

  @override
  Path getClip(Size size) {
    // The wave's top edge rises from below the screen to above it.
    // Its curve bulges most in the middle of the move, then flattens.
    final bulge = size.height * 0.25 * math.sin(t * math.pi);
    final top = size.height * (1 - t) - bulge * 0.5 * (1 - t);
    final edgeY = top + bulge;

    return Path()
      ..moveTo(0, edgeY)
      ..quadraticBezierTo(size.width * 0.55, top - bulge, size.width, top)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant _WaveClipper old) => old.t != t;
}
