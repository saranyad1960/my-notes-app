import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/me_provider.dart';
import '../providers/profile_provider.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/primary_button.dart';
import '../widgets/retry_button.dart';
import '../widgets/shimmer_box.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final actions = ref.read(profileActionsProvider.notifier);
    final error = await actions.revoke();
    // The snackbar outlives this screen, so show it before leaving.
    if (error != null && context.mounted) AppSnackbar.error(context, error);
    await actions.endSession();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(meProvider, AppSnackbar.onLoadError(context));
    final me = ref.watch(meProvider);
    final loggingOut =
        ref.watch(profileActionsProvider) == ProfileBusy.loggingOut;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Profile',
            style: TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          me.when(
            skipLoadingOnRefresh: false,
            loading: () => const ShimmerBox(width: 240, height: 90),
            error: (_, _) => RetryButton(
              label: 'Could not load profile. Tap to retry',
              onPressed: () => ref.invalidate(meProvider),
            ),
            data: (user) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _row(Icons.person_outline, user.name),
                _row(Icons.email_outlined, user.email),
                _row(Icons.phone_outlined, user.phone),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: loggingOut
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => EditProfileScreen(user: user),
                          ),
                        ),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit profile'),
                ),
              ],
            ),
          ),
          const Spacer(),
          PrimaryButton(
            text: 'Logout',
            onPressed: () => _logout(context, ref),
            isLoading: loggingOut,
          ),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Icon(icon, color: Colors.white70),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: const TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );
}
