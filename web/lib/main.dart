import 'package:flutter/material.dart';

import 'pages/landing_page.dart';
import 'pages/login_page.dart';

void main() => runApp(const SurveyApp());

class SurveyApp extends StatelessWidget {
  const SurveyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Survey System',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF1F5C73)),
      // The first page to show
      initialRoute: '/',
      // The list of all pages and their addresses
      routes: {
        '/': (context) => const LandingPage(),
        '/login': (context) => const LoginPage(),
      },
    );
  }
}
