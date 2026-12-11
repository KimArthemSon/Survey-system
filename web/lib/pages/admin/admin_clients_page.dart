import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/auth_service.dart';
import 'admin_api.dart';
import 'admin_shared.dart';

// ---------------------------------------------------------------------------
// Admin: clients (web app), module A4.1.
//
// Lists every registered client organization: active, pending, rejected and
// banned. Data comes from GET /admin/clients. This page only shows the list;
// approving and rejecting happens in the Client approvals page (A4).
// ---------------------------------------------------------------------------

class AdminClientsPage extends StatefulWidget {
  const AdminClientsPage({super.key});

  @override
  State<AdminClientsPage> createState() => _AdminClientsPageState();
}

class _AdminClientsPageState extends State<AdminClientsPage> {
  final _api = AdminApi.instance;

  List<ClientRecord> _clients = [];
  bool _loading = true;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _api.allClients();
      if (!mounted) return;
      setState(() {
        _clients = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isUnauthorized) return _sessionExpired(e.message);
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  Future<void> _sessionExpired(String message) async {
    await AuthService.instance.clearSession();
    if (!mounted) return;
    _toast(message, error: true);
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  void _toast(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: error ? adminRed : null),
    );
  }

  List<ClientRecord> get _shown {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _clients;
    return _clients
        .where(
          (c) =>
              c.name.toLowerCase().contains(q) ||
              c.email.toLowerCase().contains(q) ||
              c.contact.toLowerCase().contains(q),
        )
        .toList();
  }

  int get _pendingCount =>
      _clients.where((c) => c.status == ClientStatus.pending).length;

  // ----- layout -----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      pendingCount: _pendingCount,
      builder: (context, compact) {
        return SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 32),
          child: Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Clients',
                          style: adminDisplay(compact ? 24 : 28),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh',
                        onPressed: _loading ? null : _load,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'All registered client organizations.',
                    style: adminBody(color: adminMuted),
                  ),
                  const SizedBox(height: 24),
                  _search(),
                  const SizedBox(height: 16),
                  _body(compact),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _search() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: TextField(
        onChanged: (v) => setState(() => _query = v),
        decoration: InputDecoration(
          hintText: 'Search name, email or phone',
          prefixIcon: const Icon(Icons.search_rounded),
          filled: true,
          fillColor: Colors.white,
          contentPadding: EdgeInsets.zero,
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
    );
  }

  Widget _body(bool compact) {
    if (_loading) {
      return const AdminPanel(
        child: Padding(
          padding: EdgeInsets.all(48),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_error != null) {
      return AdminPanel(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: adminBody(color: adminRed),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _load,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    final shown = _shown;
    return AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!compact && shown.isNotEmpty) _headerRow(),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  _clients.isEmpty
                      ? 'No clients registered yet.'
                      : 'No clients match your search.',
                  style: adminBody(color: adminMuted),
                ),
              ),
            )
          else
            for (final c in shown) _clientRow(c, compact),
        ],
      ),
    );
  }

  static const _flex = [4, 3, 3, 2, 2];

  Widget _headerRow() {
    final style = adminBody(
      size: 12.5,
      weight: FontWeight.w600,
      color: adminMuted,
    );
    const heads = ['Client', 'Contact', 'Address', 'Status', 'Registered'];
    return Container(
      color: adminSurface,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      child: Row(
        children: [
          for (var i = 0; i < heads.length; i++)
            Expanded(
              flex: _flex[i],
              child: Text(heads[i], style: style),
            ),
        ],
      ),
    );
  }

  Widget _clientRow(ClientRecord c, bool compact) {
    final status = ClientStatusBadge(c.status);

    if (compact) {
      return Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: adminLine)),
        ),
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminClientLogo(c.logoUrl),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name, style: adminBody(weight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(c.email, style: adminBody(size: 13, color: adminMuted)),
                  if (c.contact.isNotEmpty)
                    Text(
                      c.contact,
                      style: adminBody(size: 13, color: adminMuted),
                    ),
                  if (c.address.isNotEmpty)
                    Text(
                      c.address,
                      style: adminBody(size: 13, color: adminMuted),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      status,
                      const SizedBox(width: 8),
                      Text(
                        'Registered ${c.joined}',
                        style: adminBody(size: 13, color: adminMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: adminLine)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        children: [
          Expanded(
            flex: _flex[0],
            child: Row(
              children: [
                AdminClientLogo(c.logoUrl),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    c.name,
                    style: adminBody(weight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: _flex[1],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.email, overflow: TextOverflow.ellipsis),
                if (c.contact.isNotEmpty)
                  Text(
                    c.contact,
                    style: adminBody(size: 12.5, color: adminMuted),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          Expanded(
            flex: _flex[2],
            child: Text(
              c.address.isEmpty ? '-' : c.address,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            flex: _flex[3],
            child: Align(alignment: Alignment.centerLeft, child: status),
          ),
          Expanded(flex: _flex[4], child: Text(c.joined)),
        ],
      ),
    );
  }
}
