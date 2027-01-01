import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Error carrying a user-presentable message from the backend.
class ApiException implements Exception {
  final String message;

  /// HTTP status, or null when the server could not be reached.
  final int? statusCode;
  const ApiException(this.message, [this.statusCode]);
}

const _fallbackError = 'Something went wrong. Please try again.';

/// Text to show the user for any error thrown by an API call.
String apiErrorMessage(Object error) =>
    error is ApiException ? error.message : _fallbackError;

/// JSON requests to `app-backend`, with errors mapped to [ApiException].
class ApiClient {
  ApiClient(this._client);

  final http.Client _client;

  /// Set per build with `--dart-define=API_BASE_URL=...`. The default only
  /// reaches a backend running on the same machine as the app.
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000/api',
  );

  /// Returns the `data` of the backend's `{"status", "data"}` response;
  /// empty for `204 No Content`.
  Future<Map<String, dynamic>> send(
    String method,
    String path, {
    Map<String, Object>? body,
    String? token,
  }) async {
    final request = http.Request(method, Uri.parse('$baseUrl/$path'));
    // Free ngrok answers a browser's GET with a warning page unless this is set.
    // The backend's CORS settings have to allow it.
    request.headers['ngrok-skip-browser-warning'] = 'true';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response res;
    try {
      res = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
    } catch (e) {
      // Debug builds only. Headers and bodies are left out: they hold tokens.
      if (kDebugMode) debugPrint('[API] $method ${request.url} failed: $e');
      throw const ApiException(
        'Unable to reach the server. Check your connection.',
      );
    }
    if (kDebugMode) {
      debugPrint('[API] $method ${request.url} -> ${res.statusCode}');
    }
    if (res.statusCode == 204) return {};
    Object? data;
    try {
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      if (body is Map) data = body['data'];
    } catch (_) {}
    if (res.statusCode >= 200 && res.statusCode < 300 && data is Map) {
      return Map<String, dynamic>.from(data);
    }
    throw ApiException(_errorMessage(data), res.statusCode);
  }

  /// Errors are `{"message": ..., "errors": {"field": ["msg", ...]}}`. A field's
  /// message says more than the general one, so it wins.
  static String _errorMessage(Object? data) {
    if (data is! Map) return _fallbackError;
    final errors = data['errors'];
    if (errors is Map) {
      for (final v in errors.values) {
        final msg = v is List && v.isNotEmpty ? v.first : v;
        if (msg is String && msg.isNotEmpty) return msg;
      }
    }
    final message = data['message'];
    return message is String && message.isNotEmpty ? message : _fallbackError;
  }
}
