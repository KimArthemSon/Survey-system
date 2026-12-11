import 'package:flutter/material.dart';

import 'auth_service.dart';

/// Shows [child] only to a logged-in user with the given [role]
/// ('admin' or 'client').
///
///  * Not logged in: goes to /login.
///  * Logged in with the other role: goes to that user's own home page, so a
///    client can never open an admin page by typing the address.
///
/// This only hides the screens. The Laravel API still checks the role on every
/// admin request, and that is what actually protects the data.
class RoleGuard extends StatelessWidget {
  const RoleGuard({super.key, required this.role, required this.child});

  final String role;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final auth = AuthService.instance;

    return ValueListenableBuilder<AppUser?>(
      valueListenable: auth.user,
      builder: (context, user, _) {
        if (user == null) return const _Redirect('/login');
        if (user.role != role) return _Redirect(auth.homeRouteFor(user));
        return child;
      },
    );
  }
}

class _Redirect extends StatefulWidget {
  const _Redirect(this.route);

  final String route;

  @override
  State<_Redirect> createState() => _RedirectState();
}

class _RedirectState extends State<_Redirect> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context)
            .pushNamedAndRemoveUntil(widget.route, (_) => false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
