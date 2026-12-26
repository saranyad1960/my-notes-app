import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/auth_api.dart';
import 'session_provider.dart';

/// Logged-in user from `GET /api/auth/me/`.
///
/// Reads (not watches) the session so logging out or renewing the token
/// doesn't trigger a refetch.
final meProvider = FutureProvider.autoDispose<AuthUser>(
  (ref) => ref
      .read(sessionProvider.notifier)
      .authorized(ref.read(authApiProvider).me),
  retry: (_, _) => null,
);
