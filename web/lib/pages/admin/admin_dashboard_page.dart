import 'package:flutter/material.dart';

import 'admin_shared.dart';

// ---------------------------------------------------------------------------
// Admin: dashboard (web app), module A3.
//
// Shows a quick picture of the whole system: total clients, active surveys
// and total responses, plus the newest clients with their status.
// Approving / rejecting new clients happens in the Client approvals page (A4).
// The Clients page (A4.1) lists all registered clients.
// Menu: Dashboard, Client approvals, Clients, Operation Reports, Log out.
//
// The numbers and clients below are SAMPLE DATA until the Laravel API is
// connected (see the TODOs).
// ---------------------------------------------------------------------------

class ClientSummary {
  ClientSummary({
    required this.name,
    required this.surveys,
    required this.responses,
    required this.joined,
    this.status = ClientStatus.active,
  });

  final String name;
  final int surveys;
  final int responses;
  final String joined;
  ClientStatus status;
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
  final int _pendingClients = 3; // badge on the Clients menu item

  // TODO: load from GET /api/admin/clients?sort=newest&limit=5.
  final List<ClientSummary> _clients = [
    ClientSummary(
      name: 'Palompon Fisherfolk Association',
      surveys: 0,
      responses: 0,
      joined: 'Dec 10, 2026',
      status: ClientStatus.pending,
    ),
    ClientSummary(
      name: 'Leyte Health Office',
      surveys: 6,
      responses: 2140,
      joined: 'Dec 8, 2026',
    ),
    ClientSummary(
      name: 'Ormoc City Planning',
      surveys: 3,
      responses: 860,
      joined: 'Dec 2, 2026',
    ),
    ClientSummary(
      name: 'Visayas Research Group',
      surveys: 9,
      responses: 4310,
      joined: 'Nov 27, 2026',
    ),
    ClientSummary(
      name: 'Merida Agri Co-op',
      surveys: 2,
      responses: 0,
      joined: 'Nov 20, 2026',
      status: ClientStatus.banned,
    ),
  ];

  Future<void> _toggleBan(ClientSummary c) async {
    final banning = c.status != ClientStatus.banned;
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
              backgroundColor: banning ? adminRed : adminPrimary,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(banning ? 'Ban client' : 'Unban client'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    // TODO: POST /api/admin/clients/{id}/ban or /unban, then refresh.
    setState(
      () => c.status = banning ? ClientStatus.banned : ClientStatus.active,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(banning ? '${c.name} banned' : '${c.name} unbanned'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      pendingCount: _pendingClients,
      builder: (context, compact) => _content(compact: compact),
    );
  }

  Widget _content({required bool compact}) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(compact ? 16 : 32),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Dashboard', style: adminDisplay(compact ? 24 : 28)),
              const SizedBox(height: 4),
              Text(
                'Activity across all clients.',
                style: adminBody(color: adminMuted),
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
      _Stat(
        'Total responses',
        _fmt(_totalResponses),
        Icons.how_to_vote_rounded,
      ),
    ];

    final children = <Widget>[];
    for (var i = 0; i < stats.length; i++) {
      if (i > 0) {
        children.add(
          compact
              ? const Divider(height: 1, color: adminLine)
              : const VerticalDivider(width: 1, color: adminLine),
        );
      }
      children.add(compact ? stats[i] : Expanded(child: stats[i]));
    }

    return AdminPanel(
      child: compact
          ? Column(children: children)
          : IntrinsicHeight(child: Row(children: children)),
    );
  }

  Widget _clientsPanel(bool compact) {
    return AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text('Newest clients', style: adminDisplay(17)),
                ),
                TextButton(
                  onPressed: () =>
                      Navigator.of(context)
                          .pushReplacementNamed('/admin/clients'),
                  child: const Text('View all clients'),
                ),
              ],
            ),
          ),
          if (!compact)
            _row(
              header: true,
              cells: const [
                'Client',
                'Surveys',
                'Responses',
                'Joined',
                'Status',
              ],
            ),
          for (final c in _clients) _clientRow(c, compact),
        ],
      ),
    );
  }

  Widget _clientRow(ClientSummary c, bool compact) {
    final status = ClientStatusBadge(c.status);

    // Pending clients are handled in the Client approvals page.
    final canBan =
        c.status == ClientStatus.active || c.status == ClientStatus.banned;

    final menu = PopupMenuButton<String>(
      tooltip: 'Actions for ${c.name}',
      onSelected: (v) {
        if (v == 'ban') _toggleBan(c);
        if (v == 'open') {
          // Pending clients are reviewed in Client approvals. The others are
          // listed in Clients.
          Navigator.of(context).pushReplacementNamed(
            c.status == ClientStatus.pending
                ? '/admin/approvals'
                : '/admin/clients',
          );
        }
      },
      itemBuilder: (_) => [
        if (canBan)
          PopupMenuItem(
            value: 'ban',
            child: Text(
              c.status == ClientStatus.banned ? 'Unban client' : 'Ban client',
              style: TextStyle(
                color: c.status == ClientStatus.banned
                    ? adminPrimary
                    : adminRed,
              ),
            ),
          ),
        PopupMenuItem(
          value: 'open',
          child: Text(
            c.status == ClientStatus.pending
                ? 'Review in Client approvals'
                : 'Open in Clients',
          ),
        ),
      ],
    );

    if (compact) {
      return Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: adminLine)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 4, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name, style: adminBody(weight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(
                    '${c.surveys} surveys, ${_fmt(c.responses)} responses',
                    style: adminBody(size: 13, color: adminMuted),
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
        ? adminBody(size: 12.5, weight: FontWeight.w600, color: adminMuted)
        : adminBody();

    return Container(
      decoration: BoxDecoration(
        color: header ? adminSurface : null,
        border: const Border(top: BorderSide(color: adminLine)),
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
                    ? adminBody(weight: FontWeight.w600)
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
        Icon(icon, color: adminPrimary, size: 22),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: adminBody(size: 13, color: adminMuted)),
              const SizedBox(height: 4),
              Text(value, style: adminDisplay(26)),
            ],
          ),
        ),
      ],
    ),
  );
}
