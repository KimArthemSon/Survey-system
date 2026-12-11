import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

// The API address lives in one place: lib/core/config/api_config.dart.
import 'config/api_config.dart';

/// An error from the API, with a message that is safe to show to the user.
class ApiException implements Exception {
  ApiException(this.statusCode, this.message, {this.errors = const {}});

  /// HTTP status code. 0 means the server could not be reached.
  final int statusCode;

  /// The message from the API (or a friendly one for network errors).
  final String message;

  /// Field errors from a 422 response, like {'email': ['...']}.
  final Map<String, List<String>> errors;

  bool get isNetwork => statusCode == 0;
  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;

  @override
  String toString() => message;
}

/// Talks to the Laravel API. Adds the Bearer token to every request and turns
/// error responses into [ApiException]s.
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  /// The Sanctum token. Set by AuthService after login.
  String? token;

  /// Called when a request that carried a token comes back 401 (the token
  /// expired or is no longer valid). Clear the session and go to login.
  void Function()? onUnauthorized;

  final http.Client _http = http.Client();
  static const _timeout = Duration(seconds: 20);

  Map<String, String> _headers({bool json = false}) => {
    // Without Accept: application/json, Laravel may redirect instead of
    // returning a JSON error.
    'Accept': 'application/json',
    if (json) 'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  Uri _uri(String path, [Map<String, String>? query]) {
    // ApiConfig.endpoint('login') takes the path without a leading slash.
    final clean = path.startsWith('/') ? path.substring(1) : path;
    return Uri.parse(ApiConfig.endpoint(clean)).replace(queryParameters: query);
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) {
    return _send(() => _http.get(_uri(path, query), headers: _headers()));
  }

  Future<Map<String, dynamic>> post(String path, {Map<String, dynamic>? body}) {
    return _send(
      () => _http.post(
        _uri(path),
        headers: _headers(json: true),
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Future<Map<String, dynamic>> delete(String path) {
    return _send(() => _http.delete(_uri(path), headers: _headers()));
  }

  /// For requests that can include images (client registration, admin
  /// accounts). To update with a file, post to the update URL with the extra
  /// field `_method: PUT`. Laravel cannot read a multipart PUT request.
  Future<Map<String, dynamic>> postMultipart(
    String path, {
    Map<String, String> fields = const {},
    List<http.MultipartFile> files = const [],
  }) {
    return _send(() async {
      final request = http.MultipartRequest('POST', _uri(path))
        ..headers.addAll(_headers())
        ..fields.addAll(fields)
        ..files.addAll(files);
      return http.Response.fromStream(await _http.send(request));
    });
  }

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function() request,
  ) async {
    final http.Response res;
    try {
      res = await request().timeout(_timeout);
    } on TimeoutException {
      throw ApiException(0, 'The server took too long to respond. Try again.');
    } catch (e) {
      // On the web, a missing CORS setting on the API also ends up here.
      debugPrint('API request failed: $e');
      throw ApiException(
        0,
        'Could not reach the server. Check your internet connection.',
      );
    }

    var json = <String, dynamic>{};
    if (res.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) json = decoded;
      } catch (_) {
        // Not JSON (for example an HTML error page). Handled below.
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return json;

    // A 401 on a request that sent a token means the session is over.
    if (res.statusCode == 401 && token != null) onUnauthorized?.call();

    final apiMessage = json['message'];
    final message = (res.statusCode >= 500 || apiMessage is! String)
        ? (res.statusCode >= 500
              ? 'Something went wrong on the server. Please try again.'
              : 'The request could not be completed.')
        : apiMessage;

    throw ApiException(res.statusCode, message, errors: _fieldErrors(json));
  }

  Map<String, List<String>> _fieldErrors(Map<String, dynamic> json) {
    final raw = json['errors'];
    if (raw is! Map) return const {};
    return {
      for (final entry in raw.entries)
        entry.key.toString(): [
          if (entry.value is List)
            for (final item in entry.value as List) item.toString(),
        ],
    };
  }
}