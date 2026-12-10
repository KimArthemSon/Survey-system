import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'pages/landing_page.dart';
import 'pages/login_page.dart';

void main() {
  // Use only the fonts bundled in /google_fonts, never download them.
  // Field officers often work with no signal.
  GoogleFonts.config.allowRuntimeFetching = false;
  runApp(const FieldOfficerApp());
}

class FieldOfficerApp extends StatelessWidget {
  const FieldOfficerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Survey System',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF4F46E5),
      ),
      initialRoute: '/',
      routes: {
        '/': (_) => const LandingPage(),
        '/login': (_) => const LoginPage(),
        // Placeholder until the dashboard (F3) is built.
        '/dashboard': (_) => const _Placeholder('Dashboard'),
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
