import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/auth_service.dart';
import 'admin_api.dart';
import 'admin_shared.dart';

// ---------------------------------------------------------------------------
// Admin: clients (web app), module A4.
//
// Shows the client registrations that are waiting for approval, with
// Approve / Reject actions. Data comes from GET /admin/pending-clients.
// The list is only changed after the server confirms an action.
//
// TODO: when the backend has an endpoint that lists ALL clients, add the
// Active / Rejected / Banned filters and ban / unban back to this page.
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
  bool _busy = false; // an approve / reject request is running
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ----- data -------------------------------------------------------------

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final list = await _api.pendingClients();
      if (!mounted) return;
      setState(() {
        _clients = list;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isUnauthorized) return _sessionExpired(e.message);
      setState(() {
        _loading = false;
        if (!silent || _clients.isEmpty) _error = e.message;
      });
    }
  }

  Future<void> _sessionExpired(String message) async {
    await AuthService.instance.clearSession();
    if (!mounted) return;
    _toast(message, error: true);
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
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

  // ----- actions ----------------------------------------------------------

  /// Runs one API call, then reloads the list from the server.
  Future<void> _run(Future<void> Function() call, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await call();
      await _load(silent: true);
      if (mounted) _toast(success);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isUnauthorized) return _sessionExpired(e.message);
      _toast(e.message, error: true);
      // The client may already have been handled (e.g. "Client is not
      // pending"), so show the current list.
      await _load(silent: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _approve(ClientRecord c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Approve ${c.name}?'),
        content: const Text(
          'The client will be able to log in and create surveys.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: adminGreen),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() => _api.approve(c.id), '${c.name} approved');
  }

  Future<void> _reject(ClientRecord c) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _RejectDialog(name: c.name),
    );
    if (reason == null || !mounted) return;
    await _run(() => _api.reject(c.id, reason), '${c.name} rejected');
  }

  void _toast(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: error ? adminRed : null),
    );
  }

  // ----- layout -----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      pendingCount: _clients.length,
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
                        onPressed: (_loading || _busy) ? null : () => _load(),
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Registrations waiting for your approval.',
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
                onPressed: () => _load(),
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
          if (_busy) const LinearProgressIndicator(minHeight: 2),
          if (!compact && shown.isNotEmpty) _headerRow(),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  _clients.isEmpty
                      ? 'No registrations waiting for approval.'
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

  static const _flex = [4, 3, 3, 2];
  static const _actionsWidth = 200.0;

  Widget _headerRow() {
    final style = adminBody(
      size: 12.5,
      weight: FontWeight.w600,
      color: adminMuted,
    );
    const heads = ['Client', 'Contact', 'Address', 'Registered'];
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

  Widget _actions(ClientRecord c) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      OutlinedButton(
        style: OutlinedButton.styleFrom(foregroundColor: adminRed),
        onPressed: _busy ? null : () => _reject(c),
        child: const Text('Reject'),
      ),
      const SizedBox(width: 8),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: adminGreen),
        onPressed: _busy ? null : () => _approve(c),
        child: const Text('Approve'),
      ),
    ],
  );

  Widget _clientRow(ClientRecord c, bool compact) {
    if (compact) {
      return Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: adminLine)),
        ),
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Logo(c.logoUrl),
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
                  Text(
                    'Registered ${c.joined}',
                    style: adminBody(size: 13, color: adminMuted),
                  ),
                  const SizedBox(height: 12),
                  _actions(c),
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
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
      child: Row(
        children: [
          Expanded(
            flex: _flex[0],
            child: Row(
              children: [
                _Logo(c.logoUrl),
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
          Expanded(flex: _flex[3], child: Text(c.joined)),
          SizedBox(
            width: _actionsWidth,
            child: Align(alignment: Alignment.centerRight, child: _actions(c)),
          ),
        ],
      ),
    );
  }
}

/// Client logo with a placeholder when there is none or it fails to load.
class _Logo extends StatelessWidget {
  const _Logo(this.url);
  final String? url;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: adminSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.apartment_rounded, size: 20, color: adminMuted),
    );

    if (url == null || url!.isEmpty) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.network(
        url!,
        width: 36,
        height: 36,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder,
      ),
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
            maxLength: 500,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Reason',
              hintText: 'The client will see this when they try to log in',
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
