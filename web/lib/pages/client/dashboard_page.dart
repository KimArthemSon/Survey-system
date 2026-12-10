import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'create_survey_page.dart';
import 'field_officers_page.dart';
import '../sticker_logo.dart';

// Brand colors (same in light and dark mode).
const _primary = Color(0xFF4F46E5);
const _accent = Color(0xFF06B6D4);
const _green = Color(0xFF10B981);
const _amber = Color(0xFFF59E0B);
const _red = Color(0xFFEF4444);

// The logged-in client organization.
// TODO: replace with the real client name and email from your Laravel API.
const _clientName = 'Client';
const _clientEmail = 'client@example.com';
const _clientInitial = 'C';

// ------------------------------------------------------------- Typography
//
// Same two families as the landing and login pages:
//  * Plus Jakarta Sans: page titles, card titles and big numbers
//  * Inter: everything else (body text, labels, buttons, tables)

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

/// Darker shade of a bright color, for small text on light backgrounds.
/// In night mode the original color is used.
Color _readable(BuildContext context, Color c) {
  if (Theme.of(context).brightness == Brightness.dark) return c;
  final hsl = HSLColor.fromColor(c);
  return hsl.lightness > 0.32 ? hsl.withLightness(0.32).toColor() : c;
}

/// Makes Inter the default font for everything under this theme
/// (buttons, snackbars, tooltips, and any text without its own style).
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
    // Darkened from 0xFF6B7280 for better contrast (matches the other pages).
    muted: Color(0xFF4B5563),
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
  const _NavItem(this.icon, this.label, [this.children = const []]);
  final IconData icon;
  final String label;

  /// Sub-pages. If this list is not empty, the item becomes a collapsible group.
  final List<String> children;
}

// Client flow:
// Dashboard / Surveys / Field Officers / Reports / Share Reports
//
//  * Surveys: create a survey, or manage it (questionnaire, publish with QR,
//    responses, settings with assigned field officers).
//  * Field Officers: add an officer, create a token, revoke or deactivate.
//  * Reports: survey reports (select survey, generate) and operation reports.
//  * Share Reports: select a survey, create viewer access, revoke access.
const _navItems = [
  _NavItem(Icons.dashboard_rounded, 'Dashboard'),
  _NavItem(Icons.assignment_rounded, 'Surveys', [
    'Create survey',
    'Manage surveys',
  ]),
  _NavItem(Icons.groups_rounded, 'Field Officers'),
  _NavItem(Icons.bar_chart_rounded, 'Reports', [
    'Survey report',
    'Operation reports',
  ]),
  _NavItem(Icons.share_rounded, 'Share Reports'),
];

// Small section titles shown above the item at this index.
const _sectionBefore = {0: 'MAIN', 2: 'FIELD TEAM', 3: 'REPORTS'};

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _index = 0; // selected sidebar item
  int? _child; // selected sub-page inside a group (null = none)
  bool _dark = false;
  bool _collapsed = false; // sidebar minimized to an icon-only rail

  // Which groups are open. All start collapsed.
  final Set<int> _expanded = {};

  // Asks for confirmation before leaving. The dialog is wrapped in the same
  // theme as the page, so it follows light or night mode.
  // Asks for confirmation before leaving. Follows light or night mode.
  Future<void> _logout() async {
    final p = _dark ? _P.dark : _P.light;
    const padding = EdgeInsets.symmetric(vertical: 18);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    final textStyle = _body(size: 14.5, weight: FontWeight.w600);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: const Color(0xFFDC2626)
                      .withValues(alpha: 0.12),
                  child: const Icon(
                    Icons.logout_rounded,
                    size: 26,
                    color: Color.fromARGB(255, 212, 68, 68),
                  ),
                ),
                const SizedBox(height: 18),
                Text('Log out?', style: _display(size: 20, color: p.ink)),
                const SizedBox(height: 8),
                Text(
                  'You will need to sign in again to access the dashboard.',
                  textAlign: TextAlign.center,
                  style: _body(size: 14, color: p.muted, height: 1.5),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.ink,
                          side: BorderSide(color: p.border),
                          padding: padding,
                          shape: shape,
                          textStyle: textStyle,
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFE5484D),
                          foregroundColor: Colors.white,
                          padding: padding,
                          shape: shape,
                          textStyle: textStyle,
                        ),
                        child: const Text('Log out'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed != true) return;
    const storage = FlutterSecureStorage();
    await storage.delete(key: 'auth_token');
    await storage.delete(key: 'auth_user');
    if (mounted) Navigator.pushReplacementNamed(context, '/login');
  }

  void _toggleTheme() => setState(() => _dark = !_dark);

  void _toggleSidebar() => setState(() => _collapsed = !_collapsed);

  void _toggleGroup(int i) => setState(() {
    if (!_expanded.remove(i)) _expanded.add(i);
  });

  // Tapping a group icon in the rail expands the sidebar and opens that group.
  void _openGroupFromRail(int i) => setState(() {
    _collapsed = false;
    _expanded.add(i);
  });

  // Opens Surveys > Create survey (used by the "Create survey" button).
  void _openCreateSurvey() => setState(() {
    _index = 1;
    _child = 0;
    _expanded.add(1);
  });

  // Opens the Field Officers page (used by the tokens card).
  void _openFieldOfficers() => setState(() {
    _index = 2;
    _child = null;
  });

  // Which page to show in the main area.
  // TODO: add the new pages here as you build them:
  //  * Surveys > Manage surveys (questionnaire, publish with QR, responses, settings)
  //  * Reports > Survey reports, Operation reports
  //  * Share Reports (select survey, create viewer access, revoke)
  Widget _bodyFor(String title) {
    if (_index == 0) {
      return _Overview(
        onCreateSurvey: _openCreateSurvey,
        onManageOfficers: _openFieldOfficers,
      );
    }
    if (_index == 1 && _child == 0) return const CreateSurveyPage();
    if (_index == 2) return const FieldOfficersPage();
    return _Placeholder(title);
  }

  Widget _sidebar({bool inDrawer = false}) {
    return _Sidebar(
      selected: _index,
      selectedChild: _child,
      expanded: _expanded,
      onToggle: _toggleGroup,
      onRailGroupTap: _openGroupFromRail,
      onSelect: (i, child) {
        setState(() {
          _index = i;
          _child = child;
          if (child != null) _expanded.add(i);
        });
        if (inDrawer) Navigator.pop(context);
      },
      onLogout: _logout,
      showProfile: inDrawer,
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = _navItems[_index];
    final title = _child == null ? item.label : item.children[_child!];

    // The Theme wrapper makes everything below follow light or night mode.
    return Theme(
      data: _withFonts(
        ThemeData(
          useMaterial3: true,
          colorSchemeSeed: _primary,
          brightness: _dark ? Brightness.dark : Brightness.light,
        ),
      ),
      child: Builder(
        builder: (context) {
          final p = _P.of(context);

          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final body = _bodyFor(title);

              if (wide) {
                return Scaffold(
                  backgroundColor: p.bg,
                  body: Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeInOut,
                        width: _collapsed ? 80 : 280,
                        child: _sidebar(),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            _TopBar(
                              title: title,
                              parent: _child == null ? null : item.label,
                              dark: _dark,
                              onToggleTheme: _toggleTheme,
                              collapsed: _collapsed,
                              onToggleSidebar: _toggleSidebar,
                              onLogout: _logout,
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
                    style: _display(
                      size: 19,
                      color: p.ink,
                      letterSpacing: -0.4,
                    ),
                  ),
                  backgroundColor: p.surface,
                  surfaceTintColor: Colors.transparent,
                  foregroundColor: p.ink,
                  elevation: 0,
                  shape: Border(bottom: BorderSide(color: p.border)),
                  actions: [
                    _ThemeToggle(dark: _dark, onPressed: _toggleTheme),
                    const _NotificationButton(),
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
    required this.selectedChild,
    required this.expanded,
    required this.onSelect,
    required this.onToggle,
    required this.onRailGroupTap,
    required this.onLogout,
    this.showProfile = true,
  });

  /// Profile card with log out at the bottom. Shown only in the mobile
  /// drawer, because on wide screens the top bar already has the avatar menu.
  final bool showProfile;

  final int selected;
  final int? selectedChild;
  final Set<int> expanded;
  final void Function(int index, int? child) onSelect;
  final ValueChanged<int> onToggle;
  final ValueChanged<int> onRailGroupTap;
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
        // Decide compact (icon-only) from the real width, so nothing
        // overflows while the width animation is running.
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 200;
            final side = compact ? 12.0 : 16.0;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ---- Logo header: same height as the top bar ----
                Container(
                  height: 72,
                  padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 24),
                  alignment: compact ? Alignment.center : Alignment.centerLeft,
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: p.border)),
                  ),
                  child: const StickerLogo(size: 40, showText: false),
                ),
                Expanded(
                  child: Padding(
                    // On wide screens the Help footer is the last item, so keep it close to the bottom edge.
                    padding: EdgeInsets.fromLTRB(
                      side,
                      16,
                      side,
                      showProfile ? 16 : 4,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ---- Menu. Scrolls on short screens.
                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var i = 0; i < _navItems.length; i++) ...[
                                  if (_sectionBefore.containsKey(i))
                                    _SectionLabel(
                                      text: _sectionBefore[i]!,
                                      compact: compact,
                                      first: i == 0,
                                    ),
                                  if (_navItems[i].children.isEmpty)
                                    _SidebarTile(
                                      item: _navItems[i],
                                      compact: compact,
                                      selected:
                                          i == selected &&
                                          selectedChild == null,
                                      onTap: () => onSelect(i, null),
                                    )
                                  else if (compact)
                                    // Rail: group icon only. Tap to expand.
                                    _SidebarTile(
                                      item: _navItems[i],
                                      compact: true,
                                      selected: false,
                                      active:
                                          i == selected &&
                                          selectedChild != null,
                                      onTap: () => onRailGroupTap(i),
                                    )
                                  else
                                    _SidebarGroup(
                                      item: _navItems[i],
                                      expanded: expanded.contains(i),
                                      activeChild: i == selected
                                          ? selectedChild
                                          : null,
                                      onToggle: () => onToggle(i),
                                      onSelectChild: (c) => onSelect(i, c),
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ),

                        // ---- Help and contact info ----
                        Divider(height: 16, color: p.border),
                        if (compact)
                          IconButton(
                            tooltip: 'Help',
                            onPressed: () => _showHelpDialog(context),
                            icon: Icon(
                              Icons.support_agent_rounded,
                              size: 22,
                              color: p.muted,
                            ),
                          )
                        else
                          const _HelpFooter(),
                        if (showProfile) const SizedBox(height: 12),

                        // ---- Profile card with log out ----
                        if (!showProfile)
                          const SizedBox.shrink()
                        else if (compact) ...[
                          Center(
                            child: CircleAvatar(
                              radius: 18,
                              backgroundColor: _primary,
                              child: Text(
                                _clientInitial,
                                style: _body(
                                  size: 14,
                                  weight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          IconButton(
                            tooltip: 'Log out',
                            onPressed: onLogout,
                            icon: Icon(
                              Icons.logout_rounded,
                              size: 20,
                              color: p.muted,
                            ),
                          ),
                        ] else
                          Container(
                            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                            decoration: BoxDecoration(
                              color: p.bg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: p.border),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 28,
                                  backgroundColor: const Color(0xFF29C5F6)
                                      .withValues(alpha: 0.16),
                                  child: const Icon(
                                    Icons.logout_rounded,
                                    size: 26,
                                    color: Color(0xFF0B5ED7),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _clientName,
                                        overflow: TextOverflow.ellipsis,
                                        style: _body(
                                          size: 14,
                                          weight: FontWeight.w600,
                                          color: p.ink,
                                        ),
                                      ),
                                      Text(
                                        _clientEmail,
                                        overflow: TextOverflow.ellipsis,
                                        style: _body(size: 12, color: p.muted),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Log out',
                                  onPressed: onLogout,
                                  icon: Icon(
                                    Icons.logout_rounded,
                                    size: 20,
                                    color: p.muted,
                                  ),
                                ),
                              ],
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
      ),
    );
  }
}

/// Small uppercase title above a group of sidebar items.
/// In the icon rail it becomes a thin divider.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.text,
    required this.compact,
    required this.first,
  });

  final String text;
  final bool compact;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    if (compact) {
      return first
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, color: p.border),
            );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(12, first ? 0 : 14, 12, 8),
      child: Text(
        text,
        style: _body(
          size: 11,
          weight: FontWeight.w700,
          color: p.muted,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}

/// A sidebar item with a collapse arrow and sub-pages underneath.
class _SidebarGroup extends StatelessWidget {
  const _SidebarGroup({
    required this.item,
    required this.expanded,
    required this.activeChild,
    required this.onToggle,
    required this.onSelectChild,
  });

  final _NavItem item;
  final bool expanded;
  final int? activeChild; // selected sub-page of this group, if any
  final VoidCallback onToggle;
  final ValueChanged<int> onSelectChild;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SidebarTile(
          item: item,
          selected: false,
          active: activeChild != null,
          onTap: onToggle,
          // The collapse sign: points down when closed, up when open.
          trailing: AnimatedRotation(
            turns: expanded ? 0.5 : 0,
            duration: const Duration(milliseconds: 200),
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 22,
              color: activeChild != null ? p.brand : p.muted,
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: expanded
              ? Padding(
                  padding: const EdgeInsets.only(left: 24, bottom: 6),
                  child: Container(
                    padding: const EdgeInsets.only(left: 10),
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(color: p.border, width: 1.5),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var c = 0; c < item.children.length; c++)
                          _SidebarSubTile(
                            label: item.children[c],
                            selected: c == activeChild,
                            onTap: () => onSelectChild(c),
                          ),
                      ],
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _SidebarSubTile extends StatelessWidget {
  const _SidebarSubTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? _primary.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(
              label,
              style: _body(
                size: 13.5,
                weight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? p.brand : p.muted,
              ),
            ),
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
    this.trailing,
    this.active = false,
    this.compact = false,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  /// Widget shown at the right end (used for the collapse arrow).
  final Widget? trailing;

  /// Highlights the text and icon without a background
  /// (used for a group that has a selected sub-page).
  final bool active;

  /// Icon-only version used when the sidebar is minimized.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);
    final highlighted = selected || active;

    if (compact) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Tooltip(
          message: item.label,
          child: Material(
            color: highlighted
                ? _primary.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Center(
                  child: Icon(
                    item.icon,
                    size: 22,
                    color: highlighted ? p.brand : p.muted,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? _primary.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    Icon(
                      item.icon,
                      size: 22,
                      color: highlighted ? p.brand : p.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.label,
                        style: _body(
                          size: 14,
                          weight: highlighted
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: highlighted ? p.brand : p.ink,
                        ),
                      ),
                    ),
                    if (trailing != null) trailing!,
                  ],
                ),
              ),
              // Accent bar on the left edge of the active item.
              if (highlighted)
                Positioned(
                  left: 0,
                  top: 10,
                  bottom: 10,
                  child: Container(
                    width: 3,
                    decoration: BoxDecoration(
                      color: p.brand,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
            ],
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
    required this.collapsed,
    required this.onToggleSidebar,
    required this.onLogout,
    this.parent,
  });

  final String title;

  /// Group name shown before the title as a breadcrumb (sub-pages only).
  final String? parent;
  final bool dark;
  final VoidCallback onToggleTheme;
  final bool collapsed;
  final VoidCallback onToggleSidebar;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          // Hide the search field when the top bar gets narrow.
          final showSearch = c.maxWidth >= 760;

          return Row(
            children: [
              // Minimize / expand the sidebar.
              IconButton(
                tooltip: collapsed ? 'Expand sidebar' : 'Minimize sidebar',
                onPressed: onToggleSidebar,
                icon: Icon(
                  collapsed ? Icons.menu_rounded : Icons.menu_open_rounded,
                  color: p.muted,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        if (parent != null)
                          TextSpan(
                            text: '$parent  ›  ',
                            style: _display(
                              size: 21,
                              color: p.muted,
                              weight: FontWeight.w600,
                              letterSpacing: -0.5,
                            ),
                          ),
                        TextSpan(text: title),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _display(
                      size: 21,
                      color: p.ink,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),
              if (showSearch) ...[
                const _SearchField(),
                const SizedBox(width: 12),
              ],
              _ThemeToggle(dark: dark, onPressed: onToggleTheme),
              const _NotificationButton(),
              const SizedBox(width: 8),
              _ProfileMenu(onLogout: onLogout),
            ],
          );
        },
      ),
    );
  }
}

/// Search box in the top bar.
/// TODO: connect it to your survey search.
class _SearchField extends StatelessWidget {
  const _SearchField();

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c),
    );

    return SizedBox(
      width: 260,
      height: 42,
      child: TextField(
        style: _body(size: 14, color: p.ink),
        cursorColor: p.brand,
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: p.bg,
          hintText: 'Search surveys...',
          hintStyle: _body(size: 14, color: p.muted),
          prefixIcon: Icon(Icons.search_rounded, size: 20, color: p.muted),
          contentPadding: EdgeInsets.zero,
          border: border(p.border),
          enabledBorder: border(p.border),
          focusedBorder: border(p.brand),
        ),
      ),
    );
  }
}

/// Bell icon with a red dot for unread notifications.
/// TODO: show the dot only when there are unread notifications.
class _NotificationButton extends StatelessWidget {
  const _NotificationButton();

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return IconButton(
      tooltip: 'Notifications',
      onPressed: () {},
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(Icons.notifications_none_rounded, color: p.muted),
          Positioned(
            right: 2,
            top: 1,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: _red,
                shape: BoxShape.circle,
                border: Border.all(color: p.surface, width: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Avatar in the top bar that opens a small account menu.
class _ProfileMenu extends StatelessWidget {
  const _ProfileMenu({required this.onLogout});

  final VoidCallback onLogout;

  Widget _row(IconData icon, String label, _P p) => Row(
    children: [
      Icon(icon, size: 20, color: p.muted),
      const SizedBox(width: 12),
      Text(label, style: _body(size: 14, color: p.ink)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return PopupMenuButton<String>(
      tooltip: 'Account',
      offset: const Offset(0, 48),
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: p.border),
      ),
      onSelected: (value) {
        if (value == 'logout') onLogout();
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _clientName,
                style: _body(size: 14, weight: FontWeight.w600, color: p.ink),
              ),
              Text(_clientEmail, style: _body(size: 12, color: p.muted)),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'profile',
          child: _row(Icons.person_outline_rounded, 'Profile', p),
        ),
        PopupMenuItem<String>(
          value: 'logout',
          child: _row(Icons.logout_rounded, 'Log out', p),
        ),
      ],
      child: CircleAvatar(
        radius: 18,
        backgroundColor: _primary,
        child: Text(
          _clientInitial,
          style: _body(size: 14, weight: FontWeight.w700, color: Colors.white),
        ),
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
            style: _display(
              size: 19,
              weight: FontWeight.w700,
              color: p.ink,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'This page is coming next.',
            style: _body(size: 14, color: p.muted),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dashboard overview
// ---------------------------------------------------------------------------

class _Overview extends StatelessWidget {
  const _Overview({
    required this.onCreateSurvey,
    required this.onManageOfficers,
  });

  /// Called by the "Create survey" button.
  final VoidCallback onCreateSurvey;

  /// Called by the "Manage" button on the field officer tokens card.
  final VoidCallback onManageOfficers;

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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Expanded(flex: 3, child: _ResponsesChart()),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 2,
                        child: Column(
                          children: [
                            _OfficerTokens(onManage: onManageOfficers),
                            const SizedBox(height: 24),
                            const _SurveyStatus(),
                          ],
                        ),
                      ),
                    ],
                  )
                else ...[
                  const _ResponsesChart(),
                  const SizedBox(height: 24),
                  _OfficerTokens(onManage: onManageOfficers),
                  const SizedBox(height: 24),
                  const _SurveyStatus(),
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
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Welcome back, $_clientName!',
          style: _display(size: 24, color: p.ink, letterSpacing: -0.7),
        ),
        const SizedBox(height: 4),
        Text(
          "Here's what's happening with your surveys.",
          style: _body(size: 14, color: p.muted),
        ),
      ],
    );

    final button = FilledButton.icon(
      onPressed: onCreateSurvey,
      icon: const Icon(Icons.add_rounded),
      label: const Text('Create survey'),
      style: FilledButton.styleFrom(
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        textStyle: _body(size: 14.5, weight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );

    return LayoutBuilder(
      builder: (context, c) {
        // Wide: text on the left, button pushed to the far right.
        if (c.maxWidth >= 560) {
          return Row(
            children: [
              Expanded(child: text),
              const SizedBox(width: 16),
              button,
            ],
          );
        }
        // Narrow: stacked.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [text, const SizedBox(height: 14), button],
        );
      },
    );
  }

  Widget _stats(double width) {
    const gap = 20.0;
    final cols = width >= 1000 ? 4 : (width >= 560 ? 2 : 1);
    final cardWidth = (width - gap * (cols - 1)) / cols;

    // TODO: replace with data from your Laravel API.
    const cards = [
      _StatCard(
        icon: Icons.assignment_rounded,
        color: _primary,
        label: 'Active surveys',
        value: '3',
        note: '12 surveys in total',
        trend: [1.0, 2.0, 2.0, 2.0, 3.0, 3.0, 3.0],
      ),
      _StatCard(
        icon: Icons.forum_rounded,
        color: _accent,
        label: 'Total responses',
        value: '1,284',
        note: '+12% this week',
        trend: [38.0, 52.0, 45.0, 70.0, 61.0, 92.0, 64.0],
      ),
      _StatCard(
        icon: Icons.groups_rounded,
        color: _green,
        label: 'Field officers',
        value: '24',
        note: 'Active tokens',
        trend: [18.0, 19.0, 21.0, 22.0, 23.0, 24.0, 24.0],
      ),
      _StatCard(
        icon: Icons.share_rounded,
        color: _amber,
        label: 'Shared reports',
        value: '5',
        note: 'Viewer access active',
        trend: [1.0, 2.0, 2.0, 3.0, 4.0, 4.0, 5.0],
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
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: Theme.of(context).brightness == Brightness.dark
                  ? 0.20
                  : 0.04,
            ),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: _display(
                    size: 16,
                    weight: FontWeight.w700,
                    color: p.ink,
                    letterSpacing: -0.3,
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
    required this.trend,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String note;

  /// Last 7 values, drawn as the small line next to the number.
  final List<double> trend;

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
                  Text(widget.label, style: _body(size: 13, color: p.muted)),
                  const SizedBox(height: 2),
                  LayoutBuilder(
                    builder: (context, c) {
                      // Hide the small line if the card is too narrow.
                      final showSpark = c.maxWidth >= 125;
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Text(
                              widget.value,
                              style: _display(
                                size: 24,
                                color: p.ink,
                                height: 1.25,
                                letterSpacing: -0.6,
                              ),
                            ),
                          ),
                          if (showSpark)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: CustomPaint(
                                size: const Size(40, 22),
                                painter: _SparklinePainter(
                                  widget.trend,
                                  widget.color,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  Text(
                    widget.note,
                    overflow: TextOverflow.ellipsis,
                    style: _body(
                      size: 12,
                      weight: FontWeight.w600,
                      color: _readable(context, widget.color),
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

/// Small line with a soft fill under it, used inside the stat cards.
class _SparklinePainter extends CustomPainter {
  const _SparklinePainter(this.data, this.color);

  final List<double> data;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2) return;

    var lo = data.first;
    var hi = data.first;
    for (final v in data) {
      if (v < lo) lo = v;
      if (v > hi) hi = v;
    }
    final range = (hi - lo) == 0 ? 1.0 : hi - lo;

    Offset point(int i) {
      final x = size.width * i / (data.length - 1);
      final y = size.height - ((data[i] - lo) / range) * (size.height - 6) - 3;
      return Offset(x, y);
    }

    final line = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < data.length; i++) {
      line.lineTo(point(i).dx, point(i).dy);
    }

    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(fill, Paint()..color = color.withValues(alpha: 0.12));
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(point(data.length - 1), 2.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) =>
      old.data != data || old.color != color;
}

// ---------------------------------------------------------------------------
// Responses chart (bar graph)
// ---------------------------------------------------------------------------

class _ResponsesChart extends StatefulWidget {
  const _ResponsesChart();

  @override
  State<_ResponsesChart> createState() => _ResponsesChartState();
}

class _ResponsesChartState extends State<_ResponsesChart> {
  // TODO: replace with data from your Laravel API.
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _values = [38, 52, 45, 70, 61, 92, 64];

  static const _chartHeight = 200.0; // height of the bar area
  static const _topPad = 34.0; // room above the tallest bar for the value tag
  static const _axisWidth = 40.0; // width of the left number column
  static const _divisions = 4; // number of grid steps

  int? _hover;

  String _fmt(int n) => n.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (m) => ',',
  );

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    final total = _values.fold<int>(0, (a, b) => a + b);
    final maxValue = _values.reduce((a, b) => a > b ? a : b);
    final peak = _values.indexOf(maxValue);
    final avg = total / _values.length;
    // Round the top of the chart up to a clean number (92 -> 100).
    final niceMax = (maxValue / 100).ceil() * 100;
    final step = niceMax ~/ _divisions;

    return _Card(
      title: 'Responses this week',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.border),
        ),
        child: Text('Last 7 days', style: _body(size: 12.5, color: p.muted)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---- Summary -----------------------------------------------------
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 10,
            runSpacing: 6,
            children: [
              Text(
                _fmt(total),
                style: _display(
                  size: 30,
                  color: p.ink,
                  height: 1,
                  letterSpacing: -1,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  'total responses',
                  style: _body(size: 14, color: p.muted),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _green.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.trending_up_rounded,
                      size: 14,
                      color: _readable(context, _green),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '12%',
                      style: _body(
                        size: 12,
                        weight: FontWeight.w600,
                        color: _readable(context, _green),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ---- Chart -------------------------------------------------------
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1200),
            builder: (context, t, _) {
              return SizedBox(
                height: _chartHeight + _topPad,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Left number column.
                    SizedBox(
                      width: _axisWidth,
                      child: Stack(
                        children: [
                          for (var k = 0; k <= _divisions; k++)
                            Positioned(
                              top:
                                  _topPad +
                                  _chartHeight * (1 - k / _divisions) -
                                  8,
                              right: 10,
                              child: Text(
                                '${step * k}',
                                style: _body(size: 11, color: p.muted),
                              ),
                            ),
                        ],
                      ),
                    ),
                    // Grid + bars + average line.
                    Expanded(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _ChartLinesPainter(
                                chartHeight: _chartHeight,
                                divisions: _divisions,
                                color: p.border,
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var i = 0; i < _values.length; i++)
                                  Expanded(child: _bar(i, t, p, niceMax, peak)),
                              ],
                            ),
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _ChartLinesPainter(
                                  chartHeight: _chartHeight,
                                  divisions: _divisions,
                                  color: _accent,
                                  averageFraction: avg / niceMax,
                                  averageOnly: true,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 10),

          // ---- Day labels --------------------------------------------------
          Padding(
            padding: const EdgeInsets.only(left: _axisWidth),
            child: Row(
              children: [
                for (var i = 0; i < _days.length; i++)
                  Expanded(
                    child: Text(
                      _days[i],
                      textAlign: TextAlign.center,
                      style: _body(
                        size: 12.5,
                        weight: (_hover == i || (_hover == null && i == peak))
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: (_hover == i || (_hover == null && i == peak))
                            ? p.ink
                            : p.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // ---- Legend ------------------------------------------------------
          Wrap(
            spacing: 24,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [_primary, _accent],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Most Responses: ${_days[peak]} (${_values[peak]})',
                    style: _body(size: 13, color: p.muted),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Container(
                      width: 4,
                      height: 2,
                      margin: const EdgeInsets.only(right: 2),
                      color: _accent,
                    ),
                  const SizedBox(width: 6),
                  Text(
                    'Daily average ${avg.round()}',
                    style: _body(size: 13, color: p.muted),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// One bar with its hover area and value tag.
  Widget _bar(int i, double t, _P p, int niceMax, int peak) {
    final value = _values[i];
    final isPeak = i == peak;
    final hovered = _hover == i;
    final showTag = hovered || (_hover == null && isPeak);

    // Bars grow in one after another.
    final grow = Interval(
      i * 0.06,
      0.64 + i * 0.06,
      curve: Curves.easeOutCubic,
    ).transform(t);
    final h = _chartHeight * (value / niceMax) * grow;

    final BoxDecoration decoration = isPeak
        ? const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [_primary, _accent],
            ),
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(10),
              bottom: Radius.circular(3),
            ),
          )
        : BoxDecoration(
            color: hovered ? p.brand.withValues(alpha: 0.6) : p.barRest,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(10),
              bottom: Radius.circular(3),
            ),
          );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = i),
      onExit: (_) => setState(() {
        if (_hover == i) _hover = null;
      }),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: 6,
            right: 6,
            bottom: 0,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 44),
                child: Container(height: h, decoration: decoration),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: h + 6,
            child: Center(
              child: AnimatedOpacity(
                opacity: showTag ? 1 : 0,
                duration: const Duration(milliseconds: 150),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: p.ink,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$value',
                    style: _body(
                      size: 12,
                      weight: FontWeight.w600,
                      color: p.surface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws the horizontal grid lines, or only the dashed average line.
class _ChartLinesPainter extends CustomPainter {
  const _ChartLinesPainter({
    required this.chartHeight,
    required this.divisions,
    required this.color,
    this.averageFraction = 0,
    this.averageOnly = false,
  });

  final double chartHeight;
  final int divisions;
  final Color color;
  final double averageFraction;
  final bool averageOnly;

  @override
  void paint(Canvas canvas, Size size) {
    final baseY = size.height;

    if (!averageOnly) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1;
      for (var k = 0; k <= divisions; k++) {
        final y = baseY - chartHeight * k / divisions;
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
      return;
    }

    // Dashed average line.
    final paint = Paint()
      ..color = color.withValues(alpha: 0.9)
      ..strokeWidth = 1.5;
    final y = baseY - chartHeight * averageFraction;
    const dash = 6.0;
    const gap = 5.0;
    for (double x = 0; x < size.width; x += dash + gap) {
      canvas.drawLine(Offset(x, y), Offset(x + dash, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ChartLinesPainter old) =>
      old.color != color ||
      old.averageFraction != averageFraction ||
      old.chartHeight != chartHeight;
}

// ---------------------------------------------------------------------------
// Field officer tokens (replaces the old "Pending field officers" card)
//
// Field officers no longer register, so there is nothing to approve. The client
// creates a token for each officer, and can revoke it at any time.
// ---------------------------------------------------------------------------

class _Officer {
  _Officer(this.name, this.tokenTail, this.status);

  final String name;

  /// Only the last characters of the token are shown, never the full token.
  final String tokenTail;

  /// 'Active', 'Revoked' or 'Deactivated'.
  String status;
}

class _OfficerTokens extends StatefulWidget {
  const _OfficerTokens({required this.onManage});

  /// Opens the full Field Officers page.
  final VoidCallback onManage;

  @override
  State<_OfficerTokens> createState() => _OfficerTokensState();
}

class _OfficerTokensState extends State<_OfficerTokens> {
  // TODO: replace with data from your Laravel API.
  final List<_Officer> _officers = [
    _Officer('Maria Santos', 'A4F2', 'Active'),
    _Officer('Juan Dela Cruz', '9C1B', 'Active'),
    _Officer('Ana Reyes', '7D3E', 'Revoked'),
    _Officer('Pedro Garcia', '2B8A', 'Deactivated'),
  ];

  Color _statusColor(String status, _P p) => switch (status) {
    'Active' => _green,
    'Revoked' => _red,
    _ => p.muted,
  };

  Future<void> _revoke(_Officer officer) async {
    final theme = Theme.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Theme(
        data: theme,
        child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Revoke token?'),
          content: Text(
            '${officer.name} will no longer be able to log in to the mobile '
            'app with this token.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: _red),
              child: const Text('Revoke'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => officer.status = 'Revoked');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("${officer.name}'s token was revoked")),
    );
    // TODO: call the Laravel API to revoke the officer's token.
  }

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);
    final activeCount = _officers.where((o) => o.status == 'Active').length;

    return _Card(
      title: 'Field officer tokens',
      trailing: TextButton(
        onPressed: widget.onManage,
        style: TextButton.styleFrom(
          foregroundColor: p.brand,
          textStyle: _body(size: 14, weight: FontWeight.w600),
        ),
        child: const Text('Manage'),
      ),
      child: _officers.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No field officers yet.',
                  style: _body(size: 14, color: p.muted),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$activeCount of ${_officers.length} tokens active',
                  style: _body(size: 13, color: p.muted),
                ),
                const SizedBox(height: 16),
                for (final o in _officers)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: _primary.withValues(alpha: 0.16),
                          child: Text(
                            o.name[0],
                            style: _body(
                              size: 14,
                              weight: FontWeight.w700,
                              color: p.brand,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                o.name,
                                overflow: TextOverflow.ellipsis,
                                style: _body(
                                  size: 14,
                                  weight: FontWeight.w600,
                                  color: p.ink,
                                ),
                              ),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: o.status,
                                      style: _body(
                                        size: 12,
                                        weight: FontWeight.w600,
                                        color: _readable(
                                          context,
                                          _statusColor(o.status, p),
                                        ),
                                      ),
                                    ),
                                    TextSpan(
                                      text: '  ·  Token ····${o.tokenTail}',
                                      style: _body(size: 12, color: p.muted),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        if (o.status == 'Active')
                          IconButton(
                            tooltip: 'Revoke token',
                            onPressed: () => _revoke(o),
                            style: IconButton.styleFrom(
                              backgroundColor: _red.withValues(alpha: 0.14),
                            ),
                            icon: const Icon(
                              Icons.block_rounded,
                              color: _red,
                              size: 20,
                            ),
                          )
                        else
                          const SizedBox(width: 48, height: 48),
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
  // TODO: replace with data from your Laravel API.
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
        style: TextButton.styleFrom(
          foregroundColor: p.brand,
          textStyle: _body(size: 14, weight: FontWeight.w600),
        ),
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
                        style: _body(
                          size: 14.5,
                          weight: FontWeight.w600,
                          color: p.ink,
                        ),
                      ),
                      Text(
                        _surveys[i].$2,
                        style: _body(size: 13, color: p.muted),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${_surveys[i].$3} responses',
                  style: _body(size: 13, color: p.muted),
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
                    style: _body(
                      size: 12,
                      weight: FontWeight.w600,
                      color: _readable(
                        context,
                        _statusColor(_surveys[i].$4, p),
                      ),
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

// ---------------------------------------------------------------------------
// Survey status (donut)
// ---------------------------------------------------------------------------

class _SurveyStatus extends StatelessWidget {
  const _SurveyStatus();

  // (label, count, color)
  // TODO: replace with data from your Laravel API.
  static const _items = [
    ('Published', 3, _green),
    ('Draft', 5, _amber),
    ('Closed', 4, Color(0xFF94A3B8)),
  ];

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);
    final total = _items.fold<int>(0, (a, b) => a + b.$2);

    return _Card(
      title: 'Survey status',
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1000),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) => SizedBox(
              width: 104,
              height: 104,
              child: CustomPaint(
                painter: _DonutPainter(
                  values: [for (final i in _items) i.$2.toDouble()],
                  colors: [for (final i in _items) i.$3],
                  trackColor: p.border,
                  progress: t,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$total',
                        style: _display(
                          size: 22,
                          color: p.ink,
                          height: 1.1,
                          letterSpacing: -0.5,
                        ),
                      ),
                      Text('surveys', style: _body(size: 11, color: p.muted)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: [
                for (final i in _items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: i.$3,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            i.$1,
                            style: _body(size: 13, color: p.muted),
                          ),
                        ),
                        Text(
                          '${i.$2}',
                          style: _body(
                            size: 13,
                            weight: FontWeight.w700,
                            color: p.ink,
                          ),
                        ),
                      ],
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

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.values,
    required this.colors,
    required this.trackColor,
    required this.progress,
  });

  final List<double> values;
  final List<Color> colors;
  final Color trackColor;
  final double progress; // 0 to 1, drives the grow-in animation

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    const twoPi = 6.283185307179586;
    const gap = 0.04; // small space between the colored parts
    final rect = (Offset.zero & size).deflate(stroke / 2);

    canvas.drawArc(
      rect,
      0,
      twoPi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = trackColor,
    );

    final total = values.fold<double>(0, (a, b) => a + b);
    var start = -1.5707963267948966; // 12 o'clock

    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / total * twoPi * progress;
      final drawn = sweep - gap > 0 ? sweep - gap : 0.0;
      canvas.drawArc(
        rect,
        start + gap / 2,
        drawn,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = colors[i],
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.progress != progress ||
      old.trackColor != trackColor ||
      old.values != values;
}

// ---------------------------------------------------------------------------
// Help and contact info (bottom of the sidebar)
// ---------------------------------------------------------------------------

// TODO: replace with your real support details.
const _supportEmail = 'support@example.com';
const _supportPhone = '+63 900 000 0000';
const _supportHours = 'Mon-Fri, 8:00 AM - 5:00 PM';

/// Light footer in the CodeChum style: a bold "Need help?" link with the
/// contact details in gray under it. Tapping it opens the full contact dialog.
class _HelpFooter extends StatelessWidget {
  const _HelpFooter();

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _showHelpDialog(context),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Need help?',
              style: _body(size: 14, weight: FontWeight.w700, color: p.brand),
            ),
            const SizedBox(height: 2),
            Text(
              _supportEmail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _body(size: 11.5, color: p.muted),
            ),
            Text(
              _supportPhone,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _body(size: 11.5, color: p.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// One line of contact info. If [copyLabel] is given, tapping it copies
/// the text to the clipboard.
class _ContactLine extends StatelessWidget {
  const _ContactLine({required this.icon, required this.text, this.copyLabel});

  final IconData icon;
  final String text;
  final String? copyLabel;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 16, color: p.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: _body(size: 12.5, color: p.ink),
            ),
          ),
        ],
      ),
    );

    if (copyLabel == null) return row;

    return Tooltip(
      message: 'Click to copy',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          Clipboard.setData(ClipboardData(text: text));
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('$copyLabel copied')));
        },
        child: row,
      ),
    );
  }
}

/// Used when the sidebar is minimized: shows the same info in a dialog.
void _showHelpDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Help'),
      content: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Contact us if you need assistance.'),
          SizedBox(height: 12),
          _ContactLine(
            icon: Icons.mail_outline_rounded,
            text: _supportEmail,
            copyLabel: 'Email',
          ),
          _ContactLine(
            icon: Icons.call_outlined,
            text: _supportPhone,
            copyLabel: 'Phone number',
          ),
          _ContactLine(icon: Icons.schedule_rounded, text: _supportHours),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
