import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ---------------------------------------------------------------------------
// Admin: dashboard (web app), module A3.
//
// Shows a quick picture of the whole system: total clients, active surveys
// and total responses, plus the newest clients with a ban / unban action.
// Menu: Dashboard, Clients (A4), Operation Reports (A5), Log out.
//
// Wide screens get a fixed sidebar; narrow screens get a drawer.
// The numbers and clients below are SAMPLE DATA until the Laravel API is
// connected (see the TODOs).
// ---------------------------------------------------------------------------

const _navy = Color(0xFF1E1B4B);
const _primary = Color(0xFF4F46E5);
const _ink = Color(0xFF111827);
const _muted = Color(0xFF6B7280);
const _line = Color(0xFFE5E7EB);
const _surface = Color(0xFFF6F7FB);
const _green = Color(0xFF059669);
const _red = Color(0xFFDC2626);

TextStyle _display(double size, {Color color = _ink}) =>
    GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: FontWeight.w800,
      color: color,
      letterSpacing: -0.5,
    );

TextStyle _body({
  double size = 14,
  FontWeight weight = FontWeight.w400,
  Color color = _ink,
}) => GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color);

class ClientSummary {
  ClientSummary({
    required this.name,
    required this.surveys,
    required this.responses,
    required this.joined,
    this.banned = false,
  });

  final String name;
  final int surveys;
  final int responses;
  final String joined;
  bool banned;
}

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  // TODO: load from GET /api/admin/dashboard.
  final int _totalClients = 24;
  final int _activeSurveys = 37;
  final int _totalResponses = 12480;

  // TODO: load from GET /api/admin/clients?sort=newest&limit=5.
  final List<ClientSummary> _clients = [
    ClientSummary(name: 'Leyte Health Office', surveys: 6, responses: 2140, joined: 'Dec 8, 2026'),
    ClientSummary(name: 'Ormoc City Planning', surveys: 3, responses: 860, joined: 'Dec 2, 2026'),
    ClientSummary(name: 'Visayas Research Group', surveys: 9, responses: 4310, joined: 'Nov 27, 2026'),
    ClientSummary(name: 'Merida Agri Co-op', surveys: 2, responses: 0, joined: 'Nov 20, 2026', banned: true),
    ClientSummary(name: 'Tacloban Youth Council', surveys: 4, responses: 1205, joined: 'Nov 14, 2026'),
  ];

  Future<void> _toggleBan(ClientSummary c) async {
    final banning = !c.banned;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(banning ? 'Ban ${c.name}?' : 'Unban ${c.name}?'),
        content: Text(
          banning
              ? 'This client and its field officers will not be able to log '
                    'in. Their surveys and data are kept.'
              : 'This client and its field officers will be able to log in '
                    'again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: banning ? _red : _primary,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(banning ? 'Ban client' : 'Unban client'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    // TODO: POST /api/admin/clients/{id}/ban or /unban, then refresh.
    setState(() => c.banned = banning);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(banning ? '${c.name} banned' : '${c.name} unbanned')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= 960;
        final content = _content(wide: wide, compact: c.maxWidth < 640);

        if (wide) {
          return Scaffold(
            backgroundColor: _surface,
            body: Row(
              children: [
                const SizedBox(width: 248, child: _Sidebar()),
                Expanded(child: content),
              ],
            ),
          );
        }
        return Scaffold(
          backgroundColor: _surface,
          appBar: AppBar(
            backgroundColor: _navy,
            foregroundColor: Colors.white,
            title: Text('Survey System', style: _display(18, color: Colors.white)),
          ),
          drawer: const Drawer(backgroundColor: _navy, child: _Sidebar()),
          body: content,
        );
      },
    );
  }

  Widget _content({required bool wide, required bool compact}) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(compact ? 16 : 32),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Dashboard', style: _display(compact ? 24 : 28)),
              const SizedBox(height: 4),
              Text(
                'Activity across all clients.',
                style: _body(color: _muted),
              ),
              const SizedBox(height: 24),
              _statsStrip(compact),
              const SizedBox(height: 24),
              _clientsPanel(compact),
            ],
          ),
        ),
      ),
    );
  }

  // One panel with three numbers, split by dividers.
  Widget _statsStrip(bool compact) {
    final stats = [
      _Stat('Total clients', _fmt(_totalClients), Icons.apartment_rounded),
      _Stat('Active surveys', _fmt(_activeSurveys), Icons.assignment_rounded),
      _Stat('Total responses', _fmt(_totalResponses), Icons.how_to_vote_rounded),
    ];

    final children = <Widget>[];
    for (var i = 0; i < stats.length; i++) {
      if (i > 0) {
        children.add(compact
            ? const Divider(height: 1, color: _line)
            : const VerticalDivider(width: 1, color: _line));
      }
      children.add(compact ? stats[i] : Expanded(child: stats[i]));
    }

    return _Panel(
      child: compact
          ? Column(children: children)
          : IntrinsicHeight(child: Row(children: children)),
    );
  }

  Widget _clientsPanel(bool compact) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              children: [
                Expanded(child: Text('Newest clients', style: _display(17))),
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).pushNamed('/admin/clients'),
                  child: const Text('View all clients'),
                ),
              ],
            ),
          ),
          if (!compact)
            _row(
              header: true,
              cells: const ['Client', 'Surveys', 'Responses', 'Joined', 'Status'],
            ),
          for (final c in _clients) _clientRow(c, compact),
        ],
      ),
    );
  }

  Widget _clientRow(ClientSummary c, bool compact) {
    final status = _StatusBadge(banned: c.banned);
    final menu = PopupMenuButton<String>(
      tooltip: 'Actions for ${c.name}',
      onSelected: (v) {
        if (v == 'ban') _toggleBan(c);
        if (v == 'surveys') {
          // TODO: pass the client id once real data is loaded.
          Navigator.of(context).pushNamed('/admin/clients');
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'surveys', child: Text('View surveys')),
        PopupMenuItem(
          value: 'ban',
          child: Text(
            c.banned ? 'Unban client' : 'Ban client',
            style: TextStyle(color: c.banned ? _primary : _red),
          ),
        ),
      ],
    );

    if (compact) {
      return Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: _line)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 4, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name, style: _body(weight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(
                    '${c.surveys} surveys, ${_fmt(c.responses)} responses',
                    style: _body(size: 13, color: _muted),
                  ),
                  const SizedBox(height: 8),
                  status,
                ],
              ),
            ),
            menu,
          ],
        ),
      );
    }

    return _row(
      cells: [c.name, '${c.surveys}', _fmt(c.responses), c.joined],
      status: status,
      trailing: menu,
    );
  }

  Widget _row({
    required List<String> cells,
    bool header = false,
    Widget? status,
    Widget? trailing,
  }) {
    const flex = [4, 2, 2, 2, 2];
    final style = header
        ? _body(size: 12.5, weight: FontWeight.w600, color: _muted)
        : _body();

    return Container(
      decoration: BoxDecoration(
        color: header ? _surface : null,
        border: const Border(top: BorderSide(color: _line)),
      ),
      padding: EdgeInsets.fromLTRB(20, header ? 10 : 6, 4, header ? 10 : 6),
      child: Row(
        children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: flex[i],
              child: Text(
                cells[i],
                style: i == 0 && !header
                    ? _body(weight: FontWeight.w600)
                    : style,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          if (status != null)
            Expanded(
              flex: flex[4],
              child: Align(alignment: Alignment.centerLeft, child: status),
            ),
          SizedBox(width: 48, child: trailing),
        ],
      ),
    );
  }

  static String _fmt(int n) => n.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
}

// ---------------------------------------------------------------------------
// Building blocks
// ---------------------------------------------------------------------------

class _Sidebar extends StatelessWidget {
  const _Sidebar();

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context)?.settings.name;

    Widget item(IconData icon, String label, String to) {
      final selected = route == to || (to == '/admin' && route == null);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: ListTile(
          selected: selected,
          selectedTileColor: Colors.white.withValues(alpha: 0.12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          leading: Icon(icon, color: Colors.white.withValues(alpha: selected ? 1 : 0.7)),
          title: Text(
            label,
            style: _body(
              weight: selected ? FontWeight.w600 : FontWeight.w500,
              color: Colors.white.withValues(alpha: selected ? 1 : 0.8),
            ),
          ),
          onTap: () {
            if (Scaffold.maybeOf(context)?.isDrawerOpen ?? false) {
              Navigator.pop(context);
            }
            if (!selected) Navigator.of(context).pushReplacementNamed(to);
          },
        ),
      );
    }

    return Container(
      color: _navy,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 4),
              child: Text('Survey System', style: _display(20, color: Colors.white)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Text(
                'Admin',
                style: _body(size: 13, color: Colors.white.withValues(alpha: 0.6)),
              ),
            ),
            item(Icons.space_dashboard_rounded, 'Dashboard', '/admin'),
            item(Icons.apartment_rounded, 'Clients', '/admin/clients'),
            item(Icons.insights_rounded, 'Operation reports', '/admin/reports'),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(12),
              child: ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                leading: Icon(Icons.logout_rounded, color: Colors.white.withValues(alpha: 0.7)),
                title: Text('Log out', style: _body(color: Colors.white.withValues(alpha: 0.8))),
                // TODO: call POST /api/logout and clear the saved session.
                onTap: () => Navigator.of(context)
                    .pushNamedAndRemoveUntil('/admin/login', (_) => false),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _line),
    ),
    child: child,
  );
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.icon);
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Row(
      children: [
        Icon(icon, color: _primary, size: 22),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: _body(size: 13, color: _muted)),
              const SizedBox(height: 4),
              Text(value, style: _display(26)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.banned});
  final bool banned;

  @override
  Widget build(BuildContext context) {
    final color = banned ? _red : _green;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        banned ? 'Banned' : 'Active',
        style: _body(size: 12.5, weight: FontWeight.w600, color: color),
      ),
    );
  }
}