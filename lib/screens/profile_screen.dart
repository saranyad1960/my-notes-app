import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_version_provider.dart';
import '../providers/me_provider.dart';
import '../providers/notes_provider.dart';
import '../providers/profile_provider.dart';
import '../services/auth_api.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/retry_button.dart';
import '../widgets/shimmer.dart';
import '../widgets/shimmer_box.dart';
import '../widgets/surface_card.dart';
import 'edit_profile_screen.dart';
import 'tags_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final actions = ref.read(profileActionsProvider.notifier);
    final error = await actions.revoke();
    // The snackbar outlives this screen, so show it before leaving.
    if (error != null && context.mounted) AppSnackbar.error(context, error);
    await actions.endSession();
  }

  void _open(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(meProvider, AppSnackbar.onLoadError(context));
    ref.listen(tagCountsProvider, AppSnackbar.onLoadError(context));
    final loggingOut =
        ref.watch(profileActionsProvider) == ProfileBusy.loggingOut;
    final theme = Theme.of(context);
    final version = ref.watch(appVersionProvider).value;
    final logout = OutlinedButton(
      onPressed: loggingOut ? null : () => _logout(context, ref),
      child: const Text('Log out'),
    );
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Profile', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 24),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ..._account(context, ref, loggingOut),
                  const SizedBox(height: 12),
                  _tagsCard(context, ref),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Read from the device, so there is no API wait to shimmer for.
          Text(
            version == null ? '' : 'v $version',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          loggingOut ? Shimmer(child: logout) : logout,
        ],
      ),
    );
  }

  /// Who is signed in, and the way to edit it.
  List<Widget> _account(BuildContext context, WidgetRef ref, bool loggingOut) =>
      ref
          .watch(meProvider)
          .when(
            skipLoadingOnRefresh: false,
            loading: () => const [
              ShimmerBox(width: double.infinity, height: 104),
              SizedBox(height: 24),
              ShimmerBox(width: double.infinity, height: 56),
            ],
            error: (_, _) => [
              RetryButton(
                label: 'Could not load profile. Tap to retry',
                onPressed: () => ref.invalidate(meProvider),
              ),
            ],
            data: (user) => [
              _identity(Theme.of(context), user),
              const SizedBox(height: 24),
              SurfaceCard(
                child: ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Edit profile'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: loggingOut
                      ? null
                      : () => _open(context, EditProfileScreen(user: user)),
                ),
              ),
            ],
          );

  Widget _identity(ThemeData theme, AuthUser user) {
    final colors = theme.colorScheme;
    final initials = user.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((word) => word.characters.take(1).toString())
        .join()
        .toUpperCase();
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return SurfaceCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          spacing: 16,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: colors.surfaceContainerHigh,
              foregroundColor: colors.onSurface,
              child: Text(initials, style: theme.textTheme.titleLarge),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name, style: theme.textTheme.titleMedium),
                  Text(user.email, style: muted),
                  Text(user.phone, style: muted),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tagsCard(BuildContext context, WidgetRef ref) {
    final tags = ref.watch(tagCountsProvider);
    return SurfaceCard(
      child: ListTile(
        leading: const Icon(Icons.sell_outlined),
        title: const Text('Tags'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            // A failed load leaves no count; the list offers the retry.
            if (tags.isLoading)
              const ShimmerBox(width: 24, height: 16)
            else if (!tags.hasError)
              Text('${tags.requireValue.length}'),
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: () => _open(context, const TagsScreen()),
      ),
    );
  }
}
