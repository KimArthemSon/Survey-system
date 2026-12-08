import 'package:flutter/material.dart';

const _primary = Color(0xFF4F46E5);
const _accent = Color(0xFF06B6D4);
const _ink = Color(0xFF111827);
const _muted = Color(0xFF6B7280);
const _bg = Color(0xFFF7F8FC);

const _gradient = LinearGradient(
  colors: [_primary, _accent],
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
);

const _maxWidth = 1100.0;
const _wideBreakpoint = 900.0;

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  final _featuresKey = GlobalKey();
  final _stepsKey = GlobalKey();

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
                _Section(child: _navbar(isWide)),
                _Section(child: _hero(isWide)),
                _Section(key: _featuresKey, child: _features(isWide)),
                _Section(key: _stepsKey, child: _steps(isWide)),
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
          const _Logo(),
          const Spacer(),
          if (isWide) ...[
            _NavLink('Features', () => _scrollTo(_featuresKey)),
            const SizedBox(width: 8),
            _NavLink('How it works', () => _scrollTo(_stepsKey)),
            const SizedBox(width: 24),
          ],
          OutlinedButton(
            onPressed: _goToLogin,
            style: OutlinedButton.styleFrom(
              foregroundColor: _primary,
              backgroundColor: Colors.white,
              side: const BorderSide(color: _primary),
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
    final copy = _heroCopy(isWide);
    const preview = _SurveyPreview();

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
        padding: EdgeInsets.only(top: isWide ? 56 : 32, bottom: 72),
        child: isWide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(flex: 6, child: copy),
                  const SizedBox(width: 48),
                  const Expanded(flex: 5, child: preview),
                ],
              )
            : Column(children: [copy, const SizedBox(height: 48), preview]),
      ),
    );
  }

  Widget _heroCopy(bool isWide) {
    final align = isWide ? CrossAxisAlignment.start : CrossAxisAlignment.center;
    final textAlign = isWide ? TextAlign.left : TextAlign.center;
    final fontSize = isWide ? 56.0 : 40.0;

    return Column(
      crossAxisAlignment: align,
      children: [
        Text(
          'Collect surveys.',
          textAlign: textAlign,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            height: 1.1,
            color: _ink,
          ),
        ),
        ShaderMask(
          shaderCallback: (rect) => _gradient.createShader(rect),
          child: Text(
            'Understand people.',
            textAlign: textAlign,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w900,
              height: 1.1,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 20),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Text(
            'Take surveys and assessments online. Manage field officers '
            'and track responses in one place.',
            textAlign: textAlign,
            style: const TextStyle(fontSize: 17, height: 1.6, color: _muted),
          ),
        ),
        const SizedBox(height: 32),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: isWide ? WrapAlignment.start : WrapAlignment.center,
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
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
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
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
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
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Log in to create your first survey.',
          textAlign: isWide ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
      ],
    );

    final button = FilledButton(
      onPressed: _goToLogin,
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: _primary,
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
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
      style: const TextStyle(color: _muted, fontSize: 13),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: isWide
          ? Row(
              children: [
                const _Logo(size: 22, fontSize: 15),
                const Spacer(),
                copyright,
              ],
            )
          : Column(
              children: [
                const _Logo(size: 22, fontSize: 15),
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

class _Logo extends StatelessWidget {
  const _Logo({this.size = 28, this.fontSize = 18});

  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.assignment_turned_in_rounded, color: _primary, size: size),
        const SizedBox(width: 10),
        Text(
          'Survey System',
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
      ],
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
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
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
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            height: 1.2,
            color: _ink,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, color: _muted),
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
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: const TextStyle(fontSize: 15, height: 1.5, color: _muted),
          ),
        ],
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
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, height: 1.5, color: _muted),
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

/// A small mock of the product: a survey card with a progress summary.
class _SurveyPreview extends StatelessWidget {
  const _SurveyPreview();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
            boxShadow: [
              BoxShadow(
                color: _primary.withValues(alpha: 0.12),
                blurRadius: 40,
                offset: const Offset(0, 20),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.assignment_rounded,
                      color: _primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Community health survey',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Live',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0891B2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '72%',
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      height: 1,
                      color: _ink,
                    ),
                  ),
                  SizedBox(width: 8),
                  Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Text(
                      'of target reached',
                      style: TextStyle(fontSize: 14, color: _muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Stack(
                  children: [
                    Container(height: 10, color: _bg),
                    FractionallySizedBox(
                      widthFactor: 0.72,
                      child: Container(
                        height: 10,
                        decoration: const BoxDecoration(gradient: _gradient),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const _OfficerRow(name: 'Field officer A', progress: 0.9),
              const SizedBox(height: 12),
              const _OfficerRow(name: 'Field officer B', progress: 0.65),
              const SizedBox(height: 12),
              const _OfficerRow(name: 'Field officer C', progress: 0.45),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfficerRow extends StatelessWidget {
  const _OfficerRow({required this.name, required this.progress});

  final String name;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: _primary.withValues(alpha: 0.1),
          child: const Icon(Icons.person_rounded, size: 16, color: _primary),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: Text(
            name,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _ink,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: _bg,
              valueColor: const AlwaysStoppedAnimation(_primary),
            ),
          ),
        ),
      ],
    );
  }
}
