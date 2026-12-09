import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'sticker_logo.dart';

const _primary = Color(0xFF4F46E5);
const _accent = Color(0xFF06B6D4);
const _ink = Color(0xFF111827);
// Darkened from 0xFF6B7280 so gray text passes WCAG AA contrast on the
// light background.
const _muted = Color(0xFF4B5563);
const _bg = Color(0xFFF7F8FC);

const _gradient = LinearGradient(
  colors: [_primary, _accent],
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
);

const _maxWidth = 1100.0;
const _wideBreakpoint = 900.0;

// TODO: replace with your real support details.
const _supportEmail = 'support@example.com';
const _supportPhone = '+63 900 000 0000';
const _supportHours = 'Mon-Fri, 8:00 AM - 5:00 PM';

// ------------------------------------------------------------- Typography
//
// Two families with clear jobs:
//  * Plus Jakarta Sans: headlines and titles (friendly, geometric, distinct)
//  * Inter: body copy, nav links and buttons (clean and very readable)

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
  double size = 16,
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

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  final _featuresKey = GlobalKey();
  final _stepsKey = GlobalKey();
  final _contactKey = GlobalKey();

  void _goToLogin() => Navigator.pushNamed(context, '/login');

  void _scrollTo(GlobalKey key) {
    final target = key.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          // Soft decorative glow behind the hero.
          const Positioned(
            top: -160,
            right: -120,
            child: _Glow(color: _accent, size: 480),
          ),
          const Positioned(
            top: -100,
            left: -160,
            child: _Glow(color: _primary, size: 420),
          ),
          SingleChildScrollView(
            child: Column(
              children: [
                // Full width (not capped) so the logo and Log in sit near
                // the screen edges. Change the 24 to adjust the edge gap.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: _navbar(isWide),
                ),
                _Section(child: _hero(isWide)),
                _Section(key: _featuresKey, child: _features(isWide)),
                _Section(key: _stepsKey, child: _steps(isWide)),
                _Section(key: _contactKey, child: _contact(isWide)),
                _Section(child: _ctaBand(isWide)),
                _Section(child: _footer(isWide)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- Navbar

  Widget _navbar(bool isWide) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Row(
        children: [
          const StickerLogo(),
          const Spacer(),
          if (isWide) ...[
            _NavLink('Features', () => _scrollTo(_featuresKey)),
            const SizedBox(width: 8),
            _NavLink('How it works', () => _scrollTo(_stepsKey)),
            const SizedBox(width: 8),
            _NavLink('Contact', () => _scrollTo(_contactKey)),
            const SizedBox(width: 24),
          ],
          OutlinedButton(
            onPressed: _goToLogin,
            style: OutlinedButton.styleFrom(
              foregroundColor: _primary,
              backgroundColor: Colors.white,
              side: const BorderSide(color: _primary),
              textStyle: _body(size: 15, weight: FontWeight.w600),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Log in'),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ Hero

  Widget _hero(bool isWide) {
    // Fades in and slides up once when the page opens.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 30),
          child: child,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: isWide ? 80 : 48),
        child: _heroCopy(isWide),
      ),
    );
  }

  Widget _heroCopy(bool isWide) {
    const textAlign = TextAlign.center;
    final fontSize = isWide ? 56.0 : 40.0;

    // Slightly looser line height, tighter tracking: better for big type.
    final headline = _display(
      size: fontSize,
      weight: FontWeight.w800,
      height: 1.18,
      letterSpacing: isWide ? -1.5 : -1.0,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text('Collect surveys.', textAlign: textAlign, style: headline),
        ShaderMask(
          shaderCallback: (rect) => _gradient.createShader(rect),
          child: Text(
            'Understand people.',
            textAlign: textAlign,
            style: headline.copyWith(color: Colors.white),
          ),
        ),
        const SizedBox(height: 20),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Text(
            'Take surveys and assessments online. Manage field officers '
            'and track responses in one place.',
            textAlign: textAlign,
            style: _body(size: 17, height: 1.65, color: _muted),
          ),
        ),
        const SizedBox(height: 32),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: _goToLogin,
              icon: const Icon(Icons.arrow_forward_rounded, size: 20),
              label: const Text('Get started'),
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 20,
                ),
                textStyle: _body(size: 16, weight: FontWeight.w600),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            TextButton(
              onPressed: () => _scrollTo(_stepsKey),
              style: TextButton.styleFrom(
                foregroundColor: _ink,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 20,
                ),
                textStyle: _body(size: 16, weight: FontWeight.w500),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('See how it works'),
            ),
          ],
        ),
      ],
    );
  }

  // -------------------------------------------------------------- Features

  Widget _features(bool isWide) {
    const cards = [
      _FeatureCard(
        icon: Icons.edit_note_rounded,
        title: 'Easy survey creation',
        description: 'Build surveys in minutes and assign them to your team.',
      ),
      _FeatureCard(
        icon: Icons.insights_rounded,
        title: 'Real-time insights',
        description: 'Watch responses come in and track progress live.',
      ),
      _FeatureCard(
        icon: Icons.groups_rounded,
        title: 'Officer management',
        description: 'Add field officers and monitor their work.',
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          const _SectionHeading(
            title: 'Everything you need to run a survey',
            subtitle: 'From the first question to the final report.',
          ),
          const SizedBox(height: 40),
          isWide
              ? IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < cards.length; i++) ...[
                        if (i > 0) const SizedBox(width: 24),
                        Expanded(child: cards[i]),
                      ],
                    ],
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(height: 16),
                      cards[i],
                    ],
                  ],
                ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- Steps

  Widget _steps(bool isWide) {
    const steps = [
      _Step(
        number: 1,
        title: 'Create',
        description: 'Write your questions and set up the survey.',
      ),
      _Step(
        number: 2,
        title: 'Assign',
        description: 'Send it to field officers or share it online.',
      ),
      _Step(
        number: 3,
        title: 'Track',
        description: 'Follow responses and progress as they arrive.',
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56),
      child: Container(
        padding: EdgeInsets.all(isWide ? 48 : 28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
        ),
        child: Column(
          children: [
            const _SectionHeading(
              title: 'How it works',
              subtitle: 'Three steps from idea to insight.',
            ),
            const SizedBox(height: 40),
            isWide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < steps.length; i++) ...[
                        if (i > 0) const _StepConnector(),
                        Expanded(child: steps[i]),
                      ],
                    ],
                  )
                : Column(
                    children: [
                      for (var i = 0; i < steps.length; i++) ...[
                        if (i > 0) const SizedBox(height: 28),
                        steps[i],
                      ],
                    ],
                  ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------- Contact

  Widget _contact(bool isWide) {
    const cards = [
      _ContactCard(
        icon: Icons.mail_outline_rounded,
        label: 'Email',
        value: _supportEmail,
        copyLabel: 'Email',
      ),
      _ContactCard(
        icon: Icons.call_outlined,
        label: 'Phone',
        value: _supportPhone,
        copyLabel: 'Phone number',
      ),
      _ContactCard(
        icon: Icons.schedule_rounded,
        label: 'Support hours',
        value: _supportHours,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 56),
      child: Column(
        children: [
          const _SectionHeading(
            title: 'Contact us',
            subtitle:
                'Need help signing in or have a question? We are here to help.',
          ),
          const SizedBox(height: 40),
          isWide
              ? IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < cards.length; i++) ...[
                        if (i > 0) const SizedBox(width: 24),
                        Expanded(child: cards[i]),
                      ],
                    ],
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(height: 16),
                      cards[i],
                    ],
                  ],
                ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- CTA band

  Widget _ctaBand(bool isWide) {
    final text = Column(
      crossAxisAlignment: isWide
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Text(
          'Ready to start collecting?',
          textAlign: isWide ? TextAlign.left : TextAlign.center,
          style: _display(size: 28, color: Colors.white, letterSpacing: -0.5),
        ),
        const SizedBox(height: 8),
        Text(
          'Log in to create your first survey.',
          textAlign: isWide ? TextAlign.left : TextAlign.center,
          style: _body(size: 16, color: Colors.white.withValues(alpha: 0.9)),
        ),
      ],
    );

    final button = FilledButton(
      onPressed: _goToLogin,
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: _primary,
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
        textStyle: _body(size: 16, weight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: const Text('Get started'),
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 48 : 28,
        vertical: isWide ? 44 : 36,
      ),
      decoration: BoxDecoration(
        gradient: _gradient,
        borderRadius: BorderRadius.circular(28),
      ),
      child: isWide
          ? Row(
              children: [
                Expanded(child: text),
                const SizedBox(width: 24),
                button,
              ],
            )
          : Column(children: [text, const SizedBox(height: 24), button]),
    );
  }

  // ---------------------------------------------------------------- Footer

  Widget _footer(bool isWide) {
    final copyright = Text(
      '© ${DateTime.now().year} Survey System',
      style: _body(size: 13, color: _muted),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: isWide
          ? Row(
              children: [
                const StickerLogo(size: 32, fontSize: 15),
                const Spacer(),
                copyright,
              ],
            )
          : Column(
              children: [
                const StickerLogo(size: 32, fontSize: 15),
                const SizedBox(height: 12),
                copyright,
              ],
            ),
    );
  }
}

// =========================================================== Shared widgets

/// Centers content and caps its width, with consistent side padding.
class _Section extends StatelessWidget {
  const _Section({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: child,
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withValues(alpha: 0.14), color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

class _NavLink extends StatelessWidget {
  const _NavLink(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: _muted,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        textStyle: _body(size: 15, weight: FontWeight.w500),
      ),
      child: Text(label),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: _display(size: 30, height: 1.25, letterSpacing: -0.6),
        ),
        const SizedBox(height: 10),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: _body(size: 16, height: 1.5, color: _muted),
        ),
      ],
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: _primary, size: 26),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: _display(
              size: 18,
              weight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: _body(size: 15, height: 1.55, color: _muted),
          ),
        ],
      ),
    );
  }
}

/// A contact detail card. If [copyLabel] is given, clicking the card copies
/// the value to the clipboard.
class _ContactCard extends StatelessWidget {
  const _ContactCard({
    required this.icon,
    required this.label,
    required this.value,
    this.copyLabel,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? copyLabel;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: _primary, size: 26),
          ),
          const SizedBox(height: 18),
          Text(
            label,
            style: _body(
              size: 13,
              weight: FontWeight.w600,
              color: _muted,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: _display(
              size: 18,
              weight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          if (copyLabel != null) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.copy_rounded, size: 14, color: _primary),
                const SizedBox(width: 6),
                Text(
                  'Click to copy',
                  style: _body(
                    size: 13,
                    weight: FontWeight.w500,
                    color: _primary,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
      ),
      child: copyLabel == null
          ? content
          : InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text('$copyLabel copied')));
              },
              child: content,
            ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.description,
  });

  final int number;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: _gradient,
          ),
          child: Text(
            '$number',
            style: _display(size: 20, color: Colors.white, height: 1),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          style: _display(
            size: 18,
            weight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: Text(
            description,
            textAlign: TextAlign.center,
            style: _body(size: 15, height: 1.55, color: _muted),
          ),
        ),
      ],
    );
  }
}

/// Dashed-looking line drawn between steps on wide screens.
class _StepConnector extends StatelessWidget {
  const _StepConnector();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 25),
      child: Container(
        width: 56,
        height: 2,
        decoration: BoxDecoration(
          gradient: _gradient,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}
