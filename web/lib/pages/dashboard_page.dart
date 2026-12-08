import 'package:flutter/material.dart';

// Brand colors (same in light and dark mode).
const _primary = Color(0xFF4F46E5);
const _accent = Color(0xFF06B6D4);
const _green = Color(0xFF10B981);
const _amber = Color(0xFFF59E0B);
const _red = Color(0xFFEF4444);

/// Colors that change between light and night mode.
class _P {
  const _P({
    required this.bg,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.border,
    required this.brand,
    required this.barRest,
  });

  final Color bg; // page background
  final Color surface; // cards, sidebar, top bar
  final Color ink; // main text
  final Color muted; // secondary text
  final Color border;
  final Color brand; // brand color used for text and icons
  final Color barRest; // non-highlighted chart bars

  static const light = _P(
    bg: Color(0xFFF7F8FC),
    surface: Colors.white,
    ink: Color(0xFF111827),
    muted: Color(0xFF6B7280),
    border: Color(0xFFE5E7EF),
    brand: Color(0xFF4F46E5),
    barRest: Color(0x294F46E5),
  );

  static const dark = _P(
    bg: Color(0xFF0F1220),
    surface: Color(0xFF171B2E),
    ink: Color(0xFFF3F4F6),
    muted: Color(0xFF9CA3AF),
    border: Color(0xFF2A3050),
    brand: Color(0xFF818CF8),
    barRest: Color(0x40818CF8),
  );

  static _P of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

class _NavItem {
  const _NavItem(this.icon, this.label);
  final IconData icon;
  final String label;
}

// Matches your workflow: Dashboard > Surveys / Account Management / View Reports
const _navItems = [
  _NavItem(Icons.dashboard_rounded, 'Dashboard'),
  _NavItem(Icons.assignment_rounded, 'Surveys'),
  _NavItem(Icons.manage_accounts_rounded, 'Account Management'),
  _NavItem(Icons.bar_chart_rounded, 'View Reports'),
];

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _index = 0;
  bool _dark = false;

  void _logout() => Navigator.pushReplacementNamed(context, '/login');

  void _toggleTheme() => setState(() => _dark = !_dark);

  Widget _sidebar({bool inDrawer = false}) {
    return _Sidebar(
      selected: _index,
      onSelect: (i) {
        setState(() => _index = i);
        if (inDrawer) Navigator.pop(context);
      },
      onLogout: _logout,
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = _navItems[_index].label;

    // The Theme wrapper makes everything below follow light or night mode.
    return Theme(
      data: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: _primary,
        brightness: _dark ? Brightness.dark : Brightness.light,
      ),
      child: Builder(
        builder: (context) {
          final p = _P.of(context);

          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final body = _index == 0
                  ? const _Overview()
                  : _Placeholder(title);

              if (wide) {
                return Scaffold(
                  backgroundColor: p.bg,
                  body: Row(
                    children: [
                      SizedBox(width: 250, child: _sidebar()),
                      Expanded(
                        child: Column(
                          children: [
                            _TopBar(
                              title: title,
                              dark: _dark,
                              onToggleTheme: _toggleTheme,
                            ),
                            Expanded(child: body),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }

              return Scaffold(
                backgroundColor: p.bg,
                appBar: AppBar(
                  title: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: p.ink,
                      fontSize: 20,
                    ),
                  ),
                  backgroundColor: p.surface,
                  surfaceTintColor: Colors.transparent,
                  foregroundColor: p.ink,
                  elevation: 0,
                  shape: Border(bottom: BorderSide(color: p.border)),
                  actions: [
                    _ThemeToggle(dark: _dark, onPressed: _toggleTheme),
                    IconButton(
                      tooltip: 'Notifications',
                      onPressed: () {},
                      icon: Icon(
                        Icons.notifications_none_rounded,
                        color: p.muted,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
                drawer: Drawer(
                  backgroundColor: p.surface,
                  child: _sidebar(inDrawer: true),
                ),
                body: body,
              );
            },
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sidebar and top bar
// ---------------------------------------------------------------------------

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.selected,
    required this.onSelect,
    required this.onLogout,
  });

  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(right: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 28),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_primary, _accent],
                        ),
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
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                  ],
                ),
              ),
              for (var i = 0; i < _navItems.length; i++)
                _SidebarTile(
                  item: _navItems[i],
                  selected: i == selected,
                  onTap: () => onSelect(i),
                ),
              const Spacer(),
              Divider(color: p.border),
              const SizedBox(height: 8),
              Row(
                children: [
                  const CircleAvatar(
                    radius: 18,
                    backgroundColor: _primary,
                    child: Text(
                      'A',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Admin',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: p.ink,
                          ),
                        ),
                        Text(
                          'admin@example.com',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _SidebarTile(
                item: const _NavItem(Icons.logout_rounded, 'Log out'),
                selected: false,
                onTap: onLogout,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? _primary.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(item.icon, size: 22, color: selected ? p.brand : p.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? p.brand : p.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.dark,
    required this.onToggleTheme,
  });

  final String title;
  final bool dark;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: p.ink,
            ),
          ),
          const Spacer(),
          // Night mode toggle, placed beside the notifications icon.
          _ThemeToggle(dark: dark, onPressed: onToggleTheme),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () {},
            icon: Icon(Icons.notifications_none_rounded, color: p.muted),
          ),
        ],
      ),
    );
  }
}

/// Moon / sun button that switches between light and night mode.
class _ThemeToggle extends StatelessWidget {
  const _ThemeToggle({required this.dark, required this.onPressed});

  final bool dark;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return IconButton(
      tooltip: dark ? 'Light mode' : 'Night mode',
      onPressed: onPressed,
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, animation) => RotationTransition(
          turns: Tween<double>(begin: 0.75, end: 1).animate(animation),
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: Icon(
          dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
          key: ValueKey(dark),
          color: dark ? _amber : p.muted,
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.construction_rounded,
            size: 48,
            color: p.brand.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text('This page is coming next.', style: TextStyle(color: p.muted)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dashboard overview
// ---------------------------------------------------------------------------

class _Overview extends StatelessWidget {
  const _Overview();

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    // Fades in and slides up once when the page opens.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 20),
          child: child,
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: LayoutBuilder(
          builder: (context, c) {
            final width = c.maxWidth;
            final twoColumns = width >= 900;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _greeting(context, p),
                const SizedBox(height: 24),
                _stats(width),
                const SizedBox(height: 24),
                if (twoColumns)
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: _ResponsesChart()),
                      SizedBox(width: 24),
                      Expanded(flex: 2, child: _PendingOfficers()),
                    ],
                  )
                else ...const [
                  _ResponsesChart(),
                  SizedBox(height: 24),
                  _PendingOfficers(),
                ],
                const SizedBox(height: 24),
                const _RecentSurveys(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _greeting(BuildContext context, _P p) {
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Welcome back, Admin',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "Here's what's happening with your surveys.",
              style: TextStyle(color: p.muted, fontSize: 15),
            ),
          ],
        ),
        FilledButton.icon(
          onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Create survey: coming next')),
          ),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Create survey'),
          style: FilledButton.styleFrom(
            backgroundColor: _primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _stats(double width) {
    const gap = 20.0;
    final cols = width >= 1000 ? 4 : (width >= 560 ? 2 : 1);
    final cardWidth = (width - gap * (cols - 1)) / cols;

    const cards = [
      _StatCard(
        icon: Icons.assignment_rounded,
        color: _primary,
        label: 'Total surveys',
        value: '12',
        note: '3 published',
      ),
      _StatCard(
        icon: Icons.forum_rounded,
        color: _accent,
        label: 'Total responses',
        value: '1,284',
        note: '+12% this week',
      ),
      _StatCard(
        icon: Icons.groups_rounded,
        color: _green,
        label: 'Field officers',
        value: '24',
        note: 'Active accounts',
      ),
      _StatCard(
        icon: Icons.pending_actions_rounded,
        color: _amber,
        label: 'Pending approvals',
        value: '3',
        note: 'Needs your review',
      ),
    ];

    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [for (final c in cards) SizedBox(width: cardWidth, child: c)],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }
}

class _StatCard extends StatefulWidget {
  const _StatCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.note,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String note;

  @override
  State<_StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<_StatCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        transform: Matrix4.translationValues(0, _hovered ? -4 : 0, 0),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.border),
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: _hovered ? 0.18 : 0.04),
              blurRadius: _hovered ? 28 : 12,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(widget.icon, color: widget.color, size: 26),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.label,
                    style: TextStyle(color: p.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.value,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: p.ink,
                    ),
                  ),
                  Text(
                    widget.note,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: widget.color,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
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
// Responses chart (bars grow in)
// ---------------------------------------------------------------------------

class _ResponsesChart extends StatelessWidget {
  const _ResponsesChart();

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _values = [120, 180, 150, 260, 210, 320, 244];
  static const _chartHeight = 180.0;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);
    final maxValue = _values.reduce((a, b) => a > b ? a : b);

    return _Card(
      title: 'Responses this week',
      trailing: Text(
        'Last 7 days',
        style: TextStyle(color: p.muted, fontSize: 13),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1100),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) {
          return Column(
            children: [
              SizedBox(
                height: _chartHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < _values.length; i++) ...[
                      Expanded(
                        child: Container(
                          height: _chartHeight * (_values[i] / maxValue) * t,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            gradient: _values[i] == maxValue
                                ? const LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [_primary, _accent],
                                  )
                                : null,
                            color: _values[i] == maxValue ? null : p.barRest,
                          ),
                        ),
                      ),
                      if (i != _values.length - 1) const SizedBox(width: 12),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (var i = 0; i < _days.length; i++) ...[
                    Expanded(
                      child: Text(
                        _days[i],
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.muted, fontSize: 12),
                      ),
                    ),
                    if (i != _days.length - 1) const SizedBox(width: 12),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pending field officers (Accept / Reject from your workflow)
// ---------------------------------------------------------------------------

class _PendingOfficers extends StatefulWidget {
  const _PendingOfficers();

  @override
  State<_PendingOfficers> createState() => _PendingOfficersState();
}

class _PendingOfficersState extends State<_PendingOfficers> {
  final List<(String, String)> _pending = [
    ('Maria Santos', 'maria.santos@example.com'),
    ('Juan Dela Cruz', 'juan.delacruz@example.com'),
    ('Ana Reyes', 'ana.reyes@example.com'),
  ];

  void _decide((String, String) officer, bool accepted) {
    setState(() => _pending.remove(officer));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${officer.$1} ${accepted ? 'accepted' : 'rejected'} as a field officer',
        ),
      ),
    );
    // TODO: call the Laravel API to accept or reject the officer.
  }

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return _Card(
      title: 'Pending field officers',
      trailing: _pending.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _amber.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${_pending.length} new',
                style: const TextStyle(
                  color: _amber,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
      child: _pending.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No pending requests.',
                  style: TextStyle(color: p.muted),
                ),
              ),
            )
          : Column(
              children: [
                for (final o in List.of(_pending))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: _primary.withValues(alpha: 0.16),
                          child: Text(
                            o.$1[0],
                            style: TextStyle(
                              color: p.brand,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                o.$1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: p.ink,
                                ),
                              ),
                              Text(
                                o.$2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: p.muted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Accept',
                          onPressed: () => _decide(o, true),
                          style: IconButton.styleFrom(
                            backgroundColor: _green.withValues(alpha: 0.14),
                          ),
                          icon: const Icon(Icons.check_rounded, color: _green),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: 'Reject',
                          onPressed: () => _decide(o, false),
                          style: IconButton.styleFrom(
                            backgroundColor: _red.withValues(alpha: 0.14),
                          ),
                          icon: const Icon(Icons.close_rounded, color: _red),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Recent surveys
// ---------------------------------------------------------------------------

class _RecentSurveys extends StatelessWidget {
  const _RecentSurveys();

  // (name, type, responses, status)
  static const _surveys = [
    ('Household Survey', 'Census', 482, 'Published'),
    ('Health Assessment', 'Health', 310, 'Published'),
    ('Farmer Livelihood', 'Agriculture', 126, 'Draft'),
    ('School Readiness', 'Education', 366, 'Closed'),
  ];

  Color _statusColor(String status, _P p) => switch (status) {
    'Published' => _green,
    'Draft' => _amber,
    _ => p.muted,
  };

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return _Card(
      title: 'Recent surveys',
      trailing: TextButton(
        onPressed: () {},
        style: TextButton.styleFrom(foregroundColor: p.brand),
        child: const Text('View all'),
      ),
      child: Column(
        children: [
          for (var i = 0; i < _surveys.length; i++) ...[
            if (i > 0) Divider(height: 28, color: p.border),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.description_rounded,
                    color: p.brand,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _surveys[i].$1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: p.ink,
                        ),
                      ),
                      Text(
                        _surveys[i].$2,
                        style: TextStyle(color: p.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${_surveys[i].$3} responses',
                  style: TextStyle(color: p.muted, fontSize: 13),
                ),
                const SizedBox(width: 16),
                Container(
                  width: 86,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: _statusColor(
                      _surveys[i].$4,
                      p,
                    ).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _surveys[i].$4,
                    style: TextStyle(
                      color: _statusColor(_surveys[i].$4, p),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
