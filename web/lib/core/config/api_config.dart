import 'package:flutter_dotenv/flutter_dotenv.dart';

class ApiConfig {
  // 1. This reads the API_BASE_URL from your .env file
  static String get baseUrl => 
      dotenv.env['API_BASE_URL'] ?? 'http://127.0.0.1:8000/api';

  // 2. This helper makes it easy to build full URLs
  static String endpoint(String path) {
    final base = baseUrl.replaceAll(RegExp(r'/+$'), '');
    final route = path.replaceAll(RegExp(r'^/+'), '');
    return '$base/$route';
  }
}