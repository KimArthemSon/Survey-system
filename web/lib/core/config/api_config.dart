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

  // 3. The API server without the /api path, e.g. http://127.0.0.1:8000.
  // Uploaded files (client logos) are served from here.
  static String get origin {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || uri.host.isEmpty) {
      return baseUrl.replaceAll(RegExp(r'/+$'), '');
    }
    return uri.replace(path: '', query: '', fragment: '').toString()
        .replaceAll(RegExp(r'/+$'), '');
  }

  /// Turns a file URL from the API into a URL on the configured API server.
  /// A relative path such as /storage/x.png is joined to [origin], and the
  /// host of a full URL is replaced, so a local address saved by the backend
  /// (http://127.0.0.1:8000/...) also loads on the deployed server.
  static String? resolveUrl(String? url) {
    final value = url?.trim() ?? '';
    if (value.isEmpty) return null;
    final path = value.startsWith('/') ? value : '/$value';
    return Uri.tryParse(origin)?.resolve(path).toString() ?? value;
  }
}