import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_fonts/google_fonts.dart';

import 'pages/admin/admin_dashboard_page.dart';
import 'pages/client/dashboard_page.dart';
import 'pages/client/landing_page.dart';
import 'pages/auth/login_page.dart';
import 'pages/client/respondent_page.dart';
import 'pages/admin/admin_approvals_page.dart';
import 'pages/admin/admin_clients_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: ".env");

  // Download the fonts before the first screen is drawn, so the text
  // doesn't switch from Roboto to Inter / Plus Jakarta Sans after loading.
  await GoogleFonts.pendingFonts([
    GoogleFonts.inter(fontWeight: FontWeight.w400),
    GoogleFonts.inter(fontWeight: FontWeight.w500),
    GoogleFonts.inter(fontWeight: FontWeight.w600),
    GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
    GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
  ]);

  runApp(const SurveyApp());
}

class SurveyApp extends StatelessWidget {
  const SurveyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Survey System',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF4F46E5)),
      initialRoute: '/',
      routes: {
        // Client: landing > login (with registration) > dashboard
        '/': (context) => const LandingPage(),
        '/login': (context) => const LoginPage(),
        '/dashboard': (context) => const DashboardPage(),

        '/admin': (context) => const AdminDashboardPage(),
        '/admin/approvals': (context) => const AdminApprovalsPage(),
        '/admin/clients': (context) => const AdminClientsPage(),
        // Placeholder until this page is built.
        '/admin/reports': (context) => const _Placeholder('Operation reports'),
      },
      // Public survey link: /#/s/<code> opens the respondent page (no login).
      onGenerateRoute: (settings) {
        final name = settings.name ?? '';
        if (name.startsWith('/s/')) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => RespondentPage(code: name.substring(3)),
          );
        }
        return null;
      },
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: const Center(child: Text('Coming soon')),
  );
}
