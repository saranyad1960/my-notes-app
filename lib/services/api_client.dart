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

  static String get baseUrl {
    // Android emulators reach the host machine through 10.0.2.2.
    final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
    return 'http://$host:8000/api';
  }

  /// Returns the decoded JSON object; empty for `204 No Content`.
  Future<Map<String, dynamic>> send(
    String method,
    String path, {
    Map<String, String>? body,
    String? token,
  }) async {
    final request = http.Request(method, Uri.parse('$baseUrl/$path'));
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
    } catch (_) {
      throw const ApiException(
        'Unable to reach the server. Check your connection.',
      );
    }
    if (res.statusCode == 204) return {};
    Object? data;
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {}
    if (res.statusCode >= 200 && res.statusCode < 300 && data is Map) {
      return Map<String, dynamic>.from(data);
    }
    throw ApiException(_errorMessage(data), res.statusCode);
  }

  /// DRF errors are `{"detail": ...}` or `{"field": ["msg", ...]}`.
  static String _errorMessage(Object? data) {
    if (data is! Map) return _fallbackError;
    if (data['detail'] != null) {
      final detail = data['detail'];
      return detail is List ? detail.first.toString() : detail.toString();
    }
    for (final v in data.values) {
      final msg = v is List && v.isNotEmpty ? v.first : v;
      if (msg is String && msg.isNotEmpty) return msg;
    }
    return _fallbackError;
  }
}
