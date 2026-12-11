import 'package:flutter/material.dart';

import 'admin_shared.dart';

// ---------------------------------------------------------------------------
// Admin: clients (web app), module A4.
//
// Every client lives here, with a status:
//   Pending  - just registered, waiting for the admin (Approve / Reject)
//   Active   - approved, can log in (can be banned)
//   Rejected - registration declined, with the reason
//   Banned   - blocked after approval (can be unbanned)
//
// SAMPLE DATA until the Laravel API is connected (see the TODOs).
// ---------------------------------------------------------------------------

class ClientRecord {
  ClientRecord({
    required this.id,
    required this.name,
    required this.contact,
    required this.email,
    required this.joined,
    this.surveys = 0,
    this.responses = 0,
    this.status = ClientStatus.pending,
    this.rejectReason,
  });

  final int id;
  final String name;
  final String contact;
  final String email;
  final String joined;
  final int surveys;
  final int responses;
  ClientStatus status;
  String? rejectReason;
}

class AdminClientsPage extends StatefulWidget {
  const AdminClientsPage({super.key});

  @override
  State<AdminClientsPage> createState() => _AdminClientsPageState();
}

class _AdminClientsPageState extends State<AdminClientsPage> {
  ClientStatus? _filter; // null = All
  String _query = '';

  // TODO: load from GET /api/admin/clients (all statuses, newest first).
  final List<ClientRecord> _clients = [
    ClientRecord(
      id: 101,
      name: 'Palompon Fisherfolk Association',
      contact: 'Maria Santos',
      email: 'maria@palompon-fisher.org',
      joined: 'Dec 10, 2026',
    ),
    ClientRecord(
      id: 102,
      name: "Baybay Women's Cooperative",
      contact: 'Liza Dela Cruz',
      email: 'liza@baybaywomen.coop',
      joined: 'Dec 9, 2026',
    ),
    ClientRecord(
      id: 103,
      name: 'Eastern Visayas Poll Lab',
      contact: 'Daniel Reyes',
      email: 'daniel@evpolllab.ph',
      joined: 'Dec 7, 2026',
    ),
    ClientRecord(
      id: 98,
      name: 'Leyte Health Office',
      contact: 'Dr. Ana Villanueva',
      email: 'ana@leytehealth.gov.ph',
      joined: 'Dec 8, 2026',
      surveys: 6,
      responses: 2140,
      status: ClientStatus.active,
    ),
    ClientRecord(
      id: 97,
      name: 'Ormoc City Planning',
      contact: 'Ramon Uy',
      email: 'ramon@ormoc.gov.ph',
      joined: 'Dec 2, 2026',
      surveys: 3,
      responses: 860,
      status: ClientStatus.active,
    ),
    ClientRecord(
      id: 95,
      name: 'QuickPolls Marketing',
      contact: 'Unknown Sender',
      email: 'info@quickpolls-promo.biz',
      joined: 'Dec 1, 2026',
      status: ClientStatus.rejected,
      rejectReason: 'Could not verify the organization.',
    ),
    ClientRecord(
      id: 90,
      name: 'Merida Agri Co-op',
      contact: 'Pedro Alvarez',
      email: 'pedro@meridaagri.coop',
      joined: 'Nov 20, 2026',
      surveys: 2,
      status: ClientStatus.banned,
    ),
  ];

  int _count(ClientStatus? s) =>
      s == null ? _clients.length : _clients.where((c) => c.status == s).length;

  List<ClientRecord> get _shown {
    final q = _query.trim().toLowerCase();
    return _clients.where((c) {
      if (_filter != null && c.status != _filter) return false;
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.email.toLowerCase().contains(q) ||
          c.contact.toLowerCase().contains(q);
    }).toList();
  }

  // ----- actions ----------------------------------------------------------

  Future<void> _approve(ClientRecord c) async {
    final ok = await _confirm(
      title: 'Approve ${c.name}?',
      message: 'The client will be able to log in and create surveys.',
      action: 'Approve',
      color: adminGreen,
    );
    if (!ok) return;

    // TODO: POST /api/admin/clients/{id}/approve, then refresh.
    setState(() {
      c.status = ClientStatus.active;
      c.rejectReason = null;
    });
    _toast('${c.name} approved');
  }

  Future<void> _reject(ClientRecord c) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _RejectDialog(name: c.name),
    );
    if (reason == null || !mounted) return;

    // TODO: POST /api/admin/clients/{id}/reject  { "reason": reason }
    setState(() {
      c.status = ClientStatus.rejected;
      c.rejectReason = reason;
    });
    _toast('${c.name} rejected');
  }

  Future<void> _toggleBan(ClientRecord c) async {
    final banning = c.status != ClientStatus.banned;
    final ok = await _confirm(
      title: banning ? 'Ban ${c.name}?' : 'Unban ${c.name}?',
      message: banning
          ? 'This client and its field officers will not be able to log in. '
                'Their surveys and data are kept.'
          : 'This client and its field officers will be able to log in again.',
      action: banning ? 'Ban client' : 'Unban client',
      color: banning ? adminRed : adminPrimary,
    );
    if (!ok) return;

    // TODO: POST /api/admin/clients/{id}/ban or /unban, then refresh.
    setState(
      () => c.status = banning ? ClientStatus.banned : ClientStatus.active,
    );
    _toast(banning ? '${c.name} banned' : '${c.name} unbanned');
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String action,
    required Color color,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true && mounted;
  }

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  // ----- layout -----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      pendingCount: _count(ClientStatus.pending),
      builder: (context, compact) {
        final shown = _shown;
        return SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 32),
          child: Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Clients', style: adminDisplay(compact ? 24 : 28)),
                  const SizedBox(height: 4),
                  Text(
                    'New registrations, approved clients and their status.',
                    style: adminBody(color: adminMuted),
                  ),
                  const SizedBox(height: 24),
                  _filters(),
                  const SizedBox(height: 16),
                  AdminPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!compact) _headerRow(),
                        if (shown.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(32),
                            child: Center(
                              child: Text(
                                'No clients found.',
                                style: adminBody(color: adminMuted),
                              ),
                            ),
                          )
                        else
                          for (final c in shown) _clientRow(c, compact),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _filters() {
    Widget chip(String label, ClientStatus? value) => ChoiceChip(
      label: Text('$label (${_count(value)})'),
      selected: _filter == value,
      onSelected: (_) => setState(() => _filter = value),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            chip('All', null),
            chip('Pending', ClientStatus.pending),
            chip('Active', ClientStatus.active),
            chip('Rejected', ClientStatus.rejected),
            chip('Banned', ClientStatus.banned),
          ],
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Search name, contact or email',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: adminLine),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: adminLine),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static const _flex = [4, 3, 2, 2, 2];
  static const _actionsWidth = 200.0;

  Widget _headerRow() {
    final style = adminBody(
      size: 12.5,
      weight: FontWeight.w600,
      color: adminMuted,
    );
    const heads = ['Client', 'Contact', 'Surveys', 'Joined', 'Status'];
    return Container(
      color: adminSurface,
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
      child: Row(
        children: [
          for (var i = 0; i < heads.length; i++)
            Expanded(
              flex: _flex[i],
              child: Text(heads[i], style: style),
            ),
          const SizedBox(width: _actionsWidth),
        ],
      ),
    );
  }

  Widget _clientRow(ClientRecord c, bool compact) {
    final pending = c.status == ClientStatus.pending;

    final reason = c.status == ClientStatus.rejected && c.rejectReason != null
        ? Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Reason: ${c.rejectReason}',
              style: adminBody(size: 12.5, color: adminMuted),
            ),
          )
        : const SizedBox.shrink();

    final actions = pending
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: adminRed),
                onPressed: () => _reject(c),
                child: const Text('Reject'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: adminGreen),
                onPressed: () => _approve(c),
                child: const Text('Approve'),
              ),
            ],
          )
        : _menu(c);

    if (compact) {
      return Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: adminLine)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 8, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name, style: adminBody(weight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(c.email, style: adminBody(size: 13, color: adminMuted)),
                  const SizedBox(height: 2),
                  Text(
                    'Joined ${c.joined}  •  ${c.surveys} surveys',
                    style: adminBody(size: 13, color: adminMuted),
                  ),
                  reason,
                  const SizedBox(height: 8),
                  ClientStatusBadge(c.status),
                  if (pending) ...[const SizedBox(height: 10), actions],
                ],
              ),
            ),
            if (!pending) _menu(c),
          ],
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: adminLine)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
      child: Row(
        children: [
          Expanded(
            flex: _flex[0],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.name,
                  style: adminBody(weight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
                reason,
              ],
            ),
          ),
          Expanded(
            flex: _flex[1],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.contact, overflow: TextOverflow.ellipsis),
                Text(
                  c.email,
                  style: adminBody(size: 12.5, color: adminMuted),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Expanded(flex: _flex[2], child: Text('${c.surveys}')),
          Expanded(flex: _flex[3], child: Text(c.joined)),
          Expanded(
            flex: _flex[4],
            child: Align(
              alignment: Alignment.centerLeft,
              child: ClientStatusBadge(c.status),
            ),
          ),
          SizedBox(
            width: _actionsWidth,
            child: Align(alignment: Alignment.centerRight, child: actions),
          ),
        ],
      ),
    );
  }

  // Menu for clients that are not pending.
  Widget _menu(ClientRecord c) {
    final items = <PopupMenuEntry<String>>[];

    if (c.status == ClientStatus.active || c.status == ClientStatus.banned) {
      items.add(
        const PopupMenuItem(value: 'surveys', child: Text('View surveys')),
      );
      items.add(
        PopupMenuItem(
          value: 'ban',
          child: Text(
            c.status == ClientStatus.banned ? 'Unban client' : 'Ban client',
            style: TextStyle(
              color: c.status == ClientStatus.banned ? adminPrimary : adminRed,
            ),
          ),
        ),
      );
    }
    if (c.status == ClientStatus.rejected) {
      items.add(
        const PopupMenuItem(value: 'approve', child: Text('Approve instead')),
      );
    }

    return PopupMenuButton<String>(
      tooltip: 'Actions for ${c.name}',
      onSelected: (v) {
        switch (v) {
          case 'ban':
            _toggleBan(c);
          case 'approve':
            _approve(c);
          case 'surveys':
            // TODO: open this client's surveys once real data is loaded.
            break;
        }
      },
      itemBuilder: (_) => items,
    );
  }
}

class _RejectDialog extends StatefulWidget {
  const _RejectDialog({required this.name});
  final String name;

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Reject ${widget.name}?'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: TextFormField(
            controller: _controller,
            maxLines: 3,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Reason',
              hintText: 'Tell the applicant why',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Please give a reason' : null,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: adminRed),
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.pop(context, _controller.text.trim());
            }
          },
          child: const Text('Reject'),
        ),
      ],
    );
  }
}
