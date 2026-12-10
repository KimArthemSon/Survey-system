import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// Brand colors (same in light and dark mode).
const kPrimary = Color(0xFF4F46E5);
const kAccent = Color(0xFF06B6D4);
const kGreen = Color(0xFF10B981);
const kAmber = Color(0xFFF59E0B);
const kRed = Color(0xFFEF4444);

/// Colors that change between light and night mode.
/// Same values as the dashboard, shared by the new survey pages.
class AppPalette {
  const AppPalette({
    required this.bg,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.border,
    required this.brand,
  });

  final Color bg; // page background
  final Color surface; // cards
  final Color ink; // main text
  final Color muted; // secondary text
  final Color border;
  final Color brand; // brand color used for text and icons

  static const light = AppPalette(
    bg: Color(0xFFF7F8FC),
    surface: Colors.white,
    ink: Color(0xFF111827),
    muted: Color(0xFF4B5563),
    border: Color(0xFFE5E7EF),
    brand: Color(0xFF4F46E5),
  );

  static const dark = AppPalette(
    bg: Color(0xFF0F1220),
    surface: Color(0xFF171B2E),
    ink: Color(0xFFF3F4F6),
    muted: Color(0xFF9CA3AF),
    border: Color(0xFF2A3050),
    brand: Color(0xFF818CF8),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Plus Jakarta Sans: titles and big numbers.
TextStyle displayStyle({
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

/// Inter: everything else.
TextStyle bodyStyle({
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

/// White rounded card with a thin border and a soft shadow.
BoxDecoration appCardDecoration(AppPalette p, {Color? borderColor}) {
  return BoxDecoration(
    color: p.surface,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: borderColor ?? p.border),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.04),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

/// Thin gradient strip used at the top of the survey header cards.
class GradientBar extends StatelessWidget {
  const GradientBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 6,
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [kPrimary, kAccent]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Zoom (used by the survey builder and the respondent page)
// ---------------------------------------------------------------------------

/// Makes all text inside [child] bigger or smaller. 1.0 is normal size.
Widget withZoom(BuildContext context, double zoom, Widget child) {
  return MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(zoom)),
    child: child,
  );
}

/// Zoom with Ctrl + mouse wheel (or a trackpad pinch).
/// While Ctrl is held the page does not scroll.
class CtrlWheelZoom extends StatefulWidget {
  const CtrlWheelZoom({
    super.key,
    required this.zoom,
    required this.onChanged,
    required this.builder,
  });

  final double zoom;
  final ValueChanged<double> onChanged;

  /// Give [physics] to the page's scroll view, so it stops scrolling
  /// while Ctrl is held and the wheel zooms instead.
  final Widget Function(BuildContext context, ScrollPhysics? physics) builder;

  static const minZoom = 0.8;
  static const maxZoom = 2.0;

  @override
  State<CtrlWheelZoom> createState() => _CtrlWheelZoomState();
}

class _CtrlWheelZoomState extends State<CtrlWheelZoom> {
  bool _ctrl = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    final pressed = HardwareKeyboard.instance.isControlPressed;
    if (pressed != _ctrl && mounted) setState(() => _ctrl = pressed);
    return false; // let other widgets see the key too
  }

  void _zoomBy(double change) {
    final z = (widget.zoom + change)
        .clamp(CtrlWheelZoom.minZoom, CtrlWheelZoom.maxZoom)
        .toDouble();
    final rounded = (z * 100).round() / 100;
    if (rounded != widget.zoom) widget.onChanged(rounded);
  }

  void _onSignal(PointerSignalEvent event) {
    final resolver = GestureBinding.instance.pointerSignalResolver;

    if (event is PointerScaleEvent) {
      // Trackpad pinch (some browsers also send Ctrl + wheel like this).
      resolver.register(event, (_) => _zoomBy((event.scale - 1) * 0.3));
    } else if (event is PointerScrollEvent &&
        HardwareKeyboard.instance.isControlPressed) {
      // Ctrl + wheel: up zooms in, down zooms out.
      resolver.register(
        event,
        (_) => _zoomBy(event.scrollDelta.dy < 0 ? 0.1 : -0.1),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerSignal: _onSignal,
      child: widget.builder(
        context,
        _ctrl ? const NeverScrollableScrollPhysics() : null,
      ),
    );
  }
}
