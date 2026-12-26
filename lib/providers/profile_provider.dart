import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/api_client.dart';
import '../services/auth_api.dart';
import 'auth_provider.dart';
import 'me_provider.dart';
import 'session_provider.dart';

enum ProfileBusy { none, saving, loggingOut }

/// Saves profile edits and logs out.
class ProfileActions extends Notifier<ProfileBusy> {
  @override
  ProfileBusy build() => ProfileBusy.none;

  /// Returns an error message, or null on success.
  Future<String?> save({required String name, required String email}) async {
    state = ProfileBusy.saving;
    try {
      await ref
          .read(sessionProvider.notifier)
          .authorized(
            (token) => ref
                .read(authApiProvider)
                .updateMe(token, name: name, email: email),
          );
      ref.invalidate(meProvider);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    } finally {
      if (ref.mounted) state = ProfileBusy.none;
    }
  }

  /// Revokes the refresh token on the server. Returns an error message if that
  /// failed; the caller ends the local session either way, via [endSession].
  Future<String?> revoke() async {
    final tokens = ref.read(sessionProvider);
    if (tokens == null) return null;
    state = ProfileBusy.loggingOut;
    try {
      await ref.read(authApiProvider).logout(tokens.refresh);
      return null;
    } catch (e) {
      return 'Logged out on this device only. ${apiErrorMessage(e)}';
    }
  }

  Future<void> endSession() {
    ref.read(authProvider.notifier).reset();
    return ref.read(sessionProvider.notifier).end();
  }
}

final profileActionsProvider =
    NotifierProvider.autoDispose<ProfileActions, ProfileBusy>(
      ProfileActions.new,
    );
