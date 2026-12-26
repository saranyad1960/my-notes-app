import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/auth_api.dart';
import '../services/token_storage.dart';

/// Tokens found on the device at startup; overridden in `main()`.
final initialTokensProvider = Provider<AuthTokens?>((ref) => null);

/// The logged-in session. Null means logged out.
class SessionNotifier extends Notifier<AuthTokens?> {
  static const _expired = ApiException(
    'Session expired. Please log in again.',
    401,
  );

  Future<AuthTokens>? _renewing;

  @override
  AuthTokens? build() => ref.read(initialTokensProvider);

  Future<void> start(AuthTokens tokens) async {
    await ref.read(tokenStorageProvider).save(tokens);
    state = tokens;
  }

  Future<void> end() async {
    state = null;
    await ref.read(tokenStorageProvider).clear();
  }

  /// Runs [call] with the access token, renewing it once if it has expired.
  Future<T> authorized<T>(Future<T> Function(String access) call) async {
    final tokens = state;
    if (tokens == null) throw _expired;
    try {
      return await call(tokens.access);
    } on ApiException catch (e) {
      if (e.statusCode != 401) rethrow;
      final current = state;
      if (current == null) throw _expired;
      // Another call already renewed while this one was in flight.
      if (current.access != tokens.access) return call(current.access);
      // The backend rotates refresh tokens, so concurrent calls must share
      // one renewal instead of reusing the same token.
      final renewed = await (_renewing ??= _renew(
        tokens,
      ).whenComplete(() => _renewing = null));
      return call(renewed.access);
    }
  }

  /// Ends the session only if the server rejects the refresh token; network
  /// and server errors keep it so the user can retry.
  Future<AuthTokens> _renew(AuthTokens old) async {
    final AuthTokens renewed;
    try {
      renewed = await ref.read(authApiProvider).refresh(old.refresh);
    } on ApiException catch (e) {
      if (e.statusCode != 401) rethrow;
      await end();
      throw _expired;
    }
    // Don't revive a session the user logged out of while we were waiting.
    if (state?.refresh != old.refresh) throw _expired;
    await start(renewed);
    return renewed;
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, AuthTokens?>(
  SessionNotifier.new,
);
