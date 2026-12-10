import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// Brand colors (same as the dashboard).
const _primary = Color(0xFF4F46E5);
const _green = Color(0xFF10B981);
const _amber = Color(0xFFF59E0B);
const _red = Color(0xFFEF4444);

// ------------------------------------------------------------- Typography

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
Color _readable(BuildContext context, Color c) {
  if (Theme.of(context).brightness == Brightness.dark) return c;
  final hsl = HSLColor.fromColor(c);
  return hsl.lightness > 0.32 ? hsl.withLightness(0.32).toColor() : c;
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
  });

  final Color bg;
  final Color surface;
  final Color ink;
  final Color muted;
  final Color border;
  final Color brand;

  static const light = _P(
    bg: Color(0xFFF7F8FC),
    surface: Colors.white,
    ink: Color(0xFF111827),
    muted: Color(0xFF4B5563),
    border: Color(0xFFE5E7EF),
    brand: Color(0xFF4F46E5),
  );

  static const dark = _P(
    bg: Color(0xFF0F1220),
    surface: Color(0xFF171B2E),
    ink: Color(0xFFF3F4F6),
    muted: Color(0xFF9CA3AF),
    border: Color(0xFF2A3050),
    brand: Color(0xFF818CF8),
  );

  static _P of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

// ---------------------------------------------------------------------------
// Data
// ---------------------------------------------------------------------------

/// A field officer added by the client. Officers do not register or have an
/// email and password. They log in on the mobile app with a token.
class _Officer {
  _Officer({
    required this.name,
    required this.contact,
    required this.tokenTail,
    required this.status,
  });

  final String name;
  final String contact; // optional phone or email, for the client's reference

  /// Only the last characters of the token are kept. The full token is shown
  /// once, when it is created.
  String tokenTail;

  /// 'Active', 'Revoked' or 'Deactivated'.
  String status;
}

// ---------------------------------------------------------------------------
// Page
// ---------------------------------------------------------------------------

class FieldOfficersPage extends StatefulWidget {
  const FieldOfficersPage({super.key});

  @override
  State<FieldOfficersPage> createState() => _FieldOfficersPageState();
}

class _FieldOfficersPageState extends State<FieldOfficersPage> {
  // TODO: replace with data from your Laravel API.
  final List<_Officer> _officers = [
    _Officer(
      name: 'Maria Santos',
      contact: '0917 000 0001',
      tokenTail: 'A4F2',
      status: 'Active',
    ),
    _Officer(
      name: 'Juan Dela Cruz',
      contact: '0917 000 0002',
      tokenTail: '9C1B',
      status: 'Active',
    ),
    _Officer(
      name: 'Ana Reyes',
      contact: '',
      tokenTail: '7D3E',
      status: 'Revoked',
    ),
    _Officer(
      name: 'Pedro Garcia',
      contact: '0917 000 0004',
      tokenTail: '2B8A',
      status: 'Deactivated',
    ),
  ];

  // Dialogs use the app's root theme by default, so wrap them in the
  // dashboard's theme to follow light or night mode.
  Future<T?> _showThemed<T>(WidgetBuilder builder) {
    final theme = Theme.of(context);
    return showDialog<T>(
      context: context,
      builder: (ctx) => Theme(data: theme, child: builder(ctx)),
    );
  }

  /// Creates a random token like FO-7KQ2-M9XA-4TDE.
  /// TODO: let the Laravel API create the token and return it once.
  String _generateToken() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // no 0/O/1/I
    final rand = Random.secure();
    String part() =>
        List.generate(4, (_) => chars[rand.nextInt(chars.length)]).join();
    return 'FO-${part()}-${part()}-${part()}';
  }

  String _tail(String token) => token.substring(token.length - 4);

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ---- Add field officer, then create their token -------------------------

  Future<void> _addOfficer() async {
    final result = await _showThemed<(String, String)>(
      (ctx) => const _AddOfficerDialog(),
    );
    if (result == null || !mounted) return;

    final token = _generateToken();
    final officer = _Officer(
      name: result.$1,
      contact: result.$2,
      tokenTail: _tail(token),
      status: 'Active',
    );
    setState(() => _officers.insert(0, officer));
    // TODO: call the Laravel API to add the officer and create the token.

    await _showToken(officer.name, token);
  }

  // ---- Create a new token (for an officer whose token was revoked) --------

  Future<void> _createNewToken(_Officer officer) async {
    final token = _generateToken();
    setState(() {
      officer.tokenTail = _tail(token);
      officer.status = 'Active';
    });
    // TODO: call the Laravel API to create a new token for this officer.

    await _showToken(officer.name, token);
  }

  /// Shows the full token once, so the client can give it to the officer.
  Future<void> _showToken(String name, String token) {
    return _showThemed<void>((ctx) => _TokenDialog(name: name, token: token));
  }

  // ---- Revoke a token / deactivate an officer -----------------------------

  Future<void> _revoke(_Officer officer) async {
    final ok = await _confirm(
      title: 'Revoke token?',
      message:
          '${officer.name} will no longer be able to log in to the mobile app '
          'with this token. You can create a new token later.',
      action: 'Revoke',
    );
    if (ok != true || !mounted) return;
    setState(() => officer.status = 'Revoked');
    _snack("${officer.name}'s token was revoked");
    // TODO: call the Laravel API to revoke the token.
  }

  Future<void> _deactivate(_Officer officer) async {
    final ok = await _confirm(
      title: 'Deactivate field officer?',
      message:
          '${officer.name} will be deactivated and their token will stop '
          'working. Their past responses are kept.',
      action: 'Deactivate',
    );
    if (ok != true || !mounted) return;
    setState(() => officer.status = 'Deactivated');
    _snack('${officer.name} was deactivated');
    // TODO: call the Laravel API to deactivate the officer.
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String action,
  }) {
    return _showThemed<bool>(
      (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: _red),
            child: Text(action),
          ),
        ],
      ),
    );
  }

  // ---- UI -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    final active = _officers.where((o) => o.status == 'Active').length;
    final revoked = _officers.where((o) => o.status == 'Revoked').length;
    final deactivated = _officers
        .where((o) => o.status == 'Deactivated')
        .length;

    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Field officers',
          style: _display(size: 24, color: p.ink, letterSpacing: -0.7),
        ),
        const SizedBox(height: 4),
        Text(
          'Add an officer and create a token. The officer uses the token to '
          'log in on the mobile app.',
          style: _body(size: 14, color: p.muted),
        ),
      ],
    );

    final addButton = FilledButton.icon(
      onPressed: _addOfficer,
      icon: const Icon(Icons.person_add_alt_1_rounded),
      label: const Text('Add officer'),
      style: FilledButton.styleFrom(
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        textStyle: _body(size: 14.5, weight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth >= 640) {
                return Row(
                  children: [
                    Expanded(child: heading),
                    const SizedBox(width: 16),
                    addButton,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [heading, const SizedBox(height: 14), addButton],
              );
            },
          ),
          const SizedBox(height: 24),

          // ---- Summary ----
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _CountPill(label: 'Active', count: active, color: _green),
              _CountPill(label: 'Revoked', count: revoked, color: _red),
              _CountPill(
                label: 'Deactivated',
                count: deactivated,
                color: p.muted,
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ---- Officer list ----
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.border),
            ),
            child: _officers.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.groups_rounded,
                            size: 44,
                            color: p.brand.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No field officers yet',
                            style: _display(
                              size: 17,
                              weight: FontWeight.w700,
                              color: p.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap "Add officer" to create the first one.',
                            style: _body(size: 14, color: p.muted),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < _officers.length; i++) ...[
                        if (i > 0) Divider(height: 28, color: p.border),
                        _OfficerRow(
                          officer: _officers[i],
                          onRevoke: () => _revoke(_officers[i]),
                          onDeactivate: () => _deactivate(_officers[i]),
                          onNewToken: () => _createNewToken(_officers[i]),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pieces
// ---------------------------------------------------------------------------

class _CountPill extends StatelessWidget {
  const _CountPill({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(label, style: _body(size: 13, color: p.muted)),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: _body(size: 13, weight: FontWeight.w700, color: p.ink),
          ),
        ],
      ),
    );
  }
}

class _OfficerRow extends StatelessWidget {
  const _OfficerRow({
    required this.officer,
    required this.onRevoke,
    required this.onDeactivate,
    required this.onNewToken,
  });

  final _Officer officer;
  final VoidCallback onRevoke;
  final VoidCallback onDeactivate;
  final VoidCallback onNewToken;

  Color _statusColor(_P p) => switch (officer.status) {
    'Active' => _green,
    'Revoked' => _red,
    _ => p.muted,
  };

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);
    final color = _statusColor(p);

    return Row(
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: _primary.withValues(alpha: 0.16),
          child: Text(
            officer.name[0].toUpperCase(),
            style: _body(size: 15, weight: FontWeight.w700, color: p.brand),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                officer.name,
                overflow: TextOverflow.ellipsis,
                style: _body(size: 14.5, weight: FontWeight.w600, color: p.ink),
              ),
              const SizedBox(height: 2),
              Text(
                officer.contact.isEmpty
                    ? 'Token ····${officer.tokenTail}'
                    : '${officer.contact}  ·  Token ····${officer.tokenTail}',
                overflow: TextOverflow.ellipsis,
                style: _body(size: 12.5, color: p.muted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 98,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            officer.status,
            style: _body(
              size: 12,
              weight: FontWeight.w600,
              color: _readable(context, color),
            ),
          ),
        ),
        const SizedBox(width: 4),
        _RowMenu(
          status: officer.status,
          onRevoke: onRevoke,
          onDeactivate: onDeactivate,
          onNewToken: onNewToken,
        ),
      ],
    );
  }
}

/// The "..." menu on each row. The actions depend on the officer's status.
class _RowMenu extends StatelessWidget {
  const _RowMenu({
    required this.status,
    required this.onRevoke,
    required this.onDeactivate,
    required this.onNewToken,
  });

  final String status;
  final VoidCallback onRevoke;
  final VoidCallback onDeactivate;
  final VoidCallback onNewToken;

  PopupMenuItem<String> _item(
    String value,
    IconData icon,
    String label,
    _P p, {
    Color? color,
  }) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20, color: color ?? p.muted),
          const SizedBox(width: 12),
          Text(label, style: _body(size: 14, color: color ?? p.ink)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    // Deactivated officers have no actions.
    if (status == 'Deactivated') {
      return const SizedBox(width: 48, height: 48);
    }

    return PopupMenuButton<String>(
      tooltip: 'Actions',
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: p.border),
      ),
      icon: Icon(Icons.more_vert_rounded, color: p.muted),
      onSelected: (value) {
        switch (value) {
          case 'revoke':
            onRevoke();
          case 'deactivate':
            onDeactivate();
          case 'new_token':
            onNewToken();
        }
      },
      itemBuilder: (context) => [
        if (status == 'Active')
          _item('revoke', Icons.block_rounded, 'Revoke token', p),
        if (status == 'Revoked')
          _item('new_token', Icons.vpn_key_rounded, 'Create new token', p),
        _item(
          'deactivate',
          Icons.person_off_rounded,
          'Deactivate officer',
          p,
          color: _red,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Dialogs
// ---------------------------------------------------------------------------

/// Asks for the officer's name (required) and a contact (optional).
/// Pops with (name, contact).
class _AddOfficerDialog extends StatefulWidget {
  const _AddOfficerDialog();

  @override
  State<_AddOfficerDialog> createState() => _AddOfficerDialogState();
}

class _AddOfficerDialogState extends State<_AddOfficerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _contact = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _contact.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, (_name.text.trim(), _contact.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Add officer'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'A token is created for the officer right after you add them.',
                style: _body(size: 13, color: p.muted),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                autofocus: true,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Full name',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter the officer\'s name'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _contact,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Phone or email (optional)',
                  helperText: 'For your reference only. Not used to log in.',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: _primary),
          child: const Text('Add and create token'),
        ),
      ],
    );
  }
}

/// Shows a new token once, with a copy button. The client gives this token to
/// the field officer, who uses it to log in on the mobile app.
class _TokenDialog extends StatelessWidget {
  const _TokenDialog({required this.name, required this.token});

  final String name;
  final String token;

  @override
  Widget build(BuildContext context) {
    final p = _P.of(context);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Token created'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Give this token to $name. They enter it on the mobile app to '
              'log in.',
              style: _body(size: 14, color: p.ink),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: p.bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      token,
                      style: GoogleFonts.robotoMono(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy token',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: token));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Token copied')),
                      );
                    },
                    icon: Icon(Icons.copy_rounded, size: 20, color: p.brand),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: _readable(context, _amber),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Copy it now. For security, the full token is shown only '
                    'once. You can revoke it and create a new one anytime.',
                    style: _body(size: 12.5, color: p.muted, height: 1.4),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          style: FilledButton.styleFrom(backgroundColor: _primary),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
