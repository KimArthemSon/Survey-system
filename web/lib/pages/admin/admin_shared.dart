import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/auth_service.dart';
import '../../core/config/api_config.dart';

// ---------------------------------------------------------------------------
// Shared admin UI: colors, text styles, sidebar, page shell, panel, badge.
// Extracted from admin_dashboard_page.dart so every admin page looks the same.
// ---------------------------------------------------------------------------

const adminNavy = Color(0xFF1E1B4B);
const adminPrimary = Color(0xFF4F46E5);
const adminInk = Color(0xFF111827);
const adminMuted = Color(0xFF6B7280);
const adminLine = Color(0xFFE5E7EB);
const adminSurface = Color(0xFFF6F7FB);
const adminGreen = Color(0xFF059669);
const adminRed = Color(0xFFDC2626);
const adminAmber = Color(0xFFD97706);

TextStyle adminDisplay(double size, {Color color = adminInk}) =>
    GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: FontWeight.w800,
      color: color,
      letterSpacing: -0.5,
    );

TextStyle adminBody({
  double size = 14,
  FontWeight weight = FontWeight.w400,
  Color color = adminInk,
}) => GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color);

/// Page frame: fixed sidebar on wide screens, drawer on narrow ones.
/// [builder] receives `compact` (true under 640px).
class AdminShell extends StatelessWidget {
  const AdminShell({super.key, required this.builder, this.pendingCount = 0});

  final Widget Function(BuildContext context, bool compact) builder;

  /// Clients waiting for approval. Shown as a badge on the "Client approvals"
  /// menu item.
  final int pendingCount;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= 960;
        final content = builder(context, c.maxWidth < 640);
        final sidebar = AdminSidebar(pendingCount: pendingCount);

        if (wide) {
          return Scaffold(
            backgroundColor: adminSurface,
            body: Row(
              children: [
                SizedBox(width: 248, child: sidebar),
                Expanded(child: content),
              ],
            ),
          );
        }
        return Scaffold(
          backgroundColor: adminSurface,
          appBar: AppBar(
            backgroundColor: adminNavy,
            foregroundColor: Colors.white,
            title: Text(
              'Survey System',
              style: adminDisplay(18, color: Colors.white),
            ),
          ),
          drawer: Drawer(backgroundColor: adminNavy, child: sidebar),
          body: content,
        );
      },
    );
  }
}

class AdminSidebar extends StatelessWidget {
  const AdminSidebar({super.key, this.pendingCount = 0});
  final int pendingCount;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context)?.settings.name;

    Widget item(IconData icon, String label, String to, {int badge = 0}) {
      final selected = route == to || (to == '/admin' && route == null);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: ListTile(
          selected: selected,
          selectedTileColor: Colors.white.withValues(alpha: 0.12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          leading: Icon(
            icon,
            color: Colors.white.withValues(alpha: selected ? 1 : 0.7),
          ),
          title: Text(
            label,
            style: adminBody(
              weight: selected ? FontWeight.w600 : FontWeight.w500,
              color: Colors.white.withValues(alpha: selected ? 1 : 0.8),
            ),
          ),
          trailing: badge > 0
              ? Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: adminAmber,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$badge',
                    style: adminBody(
                      size: 12,
                      weight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                )
              : null,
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
      color: adminNavy,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 4),
              child: Text(
                'Survey System',
                style: adminDisplay(20, color: Colors.white),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Text(
                'Admin',
                style: adminBody(
                  size: 13,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
            ),
            item(Icons.space_dashboard_rounded, 'Dashboard', '/admin'),
            item(
              Icons.pending_actions_rounded,
              'Client approvals',
              '/admin/approvals',
              badge: pendingCount,
            ),
            item(Icons.apartment_rounded, 'Clients', '/admin/clients'),
            item(Icons.insights_rounded, 'Operation reports', '/admin/reports'),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(12),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(
                  Icons.logout_rounded,
                  color: Colors.white.withValues(alpha: 0.7),
                ),
                title: Text(
                  'Log out',
                  style: adminBody(color: Colors.white.withValues(alpha: 0.8)),
                ),
                onTap: () async {
                  final navigator = Navigator.of(context);
                  await AuthService.instance.logout();
                  navigator.pushNamedAndRemoveUntil('/login', (_) => false);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminPanel extends StatelessWidget {
  const AdminPanel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: adminLine),
    ),
    child: child,
  );
}

class AdminBadge extends StatelessWidget {
  const AdminBadge(this.label, this.color, {super.key});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: adminBody(size: 12.5, weight: FontWeight.w600, color: color),
    ),
  );
}

/// Client logo with a placeholder when there is none or it fails to load.
/// The URL is resolved against the API base URL, so it works locally and when
/// the app is deployed.
class AdminClientLogo extends StatelessWidget {
  const AdminClientLogo(this.url, {super.key, this.size = 36});
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: adminSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        Icons.apartment_rounded,
        size: size * 0.55,
        color: adminMuted,
      ),
    );

    final resolved = ApiConfig.resolveUrl(url);
    if (resolved == null) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.network(
        resolved,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}

/// Where a client stands. New registrations start as [pending].
enum ClientStatus { pending, active, rejected, banned, deactivated }

class ClientStatusBadge extends StatelessWidget {
  const ClientStatusBadge(this.status, {super.key});
  final ClientStatus status;

  @override
  Widget build(BuildContext context) => switch (status) {
    ClientStatus.pending => const AdminBadge('Pending', adminAmber),
    ClientStatus.active => const AdminBadge('Active', adminGreen),
    ClientStatus.rejected => const AdminBadge('Rejected', adminMuted),
    ClientStatus.banned => const AdminBadge('Banned', adminRed),
    ClientStatus.deactivated => const AdminBadge('Deactivated', adminMuted),
  };
}
