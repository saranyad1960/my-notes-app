import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Access + refresh token pair issued by the backend.
class AuthTokens {
  final String access;
  final String refresh;
  const AuthTokens(this.access, this.refresh);

  factory AuthTokens.fromJson(Map<String, dynamic> json) =>
      AuthTokens(json['access'] as String, json['refresh'] as String);

  Map<String, String> toJson() => {'access': access, 'refresh': refresh};
}

/// Persists the tokens, encrypted, so the session survives restarts.
class TokenStorage {
  static const _key = 'auth_tokens';
  static const _storage = FlutterSecureStorage();

  /// Returns null when nothing is saved or the saved value can't be read.
  Future<AuthTokens?> read() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return null;
      return AuthTokens.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(AuthTokens tokens) =>
      _storage.write(key: _key, value: jsonEncode(tokens.toJson()));

  Future<void> clear() => _storage.delete(key: _key);
}

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());
