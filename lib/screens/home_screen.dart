import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/me_provider.dart';
import '../providers/notes_provider.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/note_card.dart';
import '../widgets/note_list_shimmer.dart';
import '../widgets/primary_button.dart';
import '../widgets/retry_button.dart';
import '../widgets/shimmer_box.dart';
import '../widgets/stat_tile.dart';
import 'note_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(meProvider, AppSnackbar.onLoadError(context));
    ref.listen(recentNotesProvider, AppSnackbar.onLoadError(context));
    ref.listen(statsProvider, AppSnackbar.onLoadError(context));
    final me = ref.watch(meProvider);
    final notes = ref.watch(recentNotesProvider);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: me.when(
            skipLoadingOnRefresh: false,
            loading: () => const ShimmerBox(width: 200, height: 34),
            error: (_, _) => RetryButton(
              label: 'Could not load profile. Tap to retry',
              onPressed: () => ref.invalidate(meProvider),
            ),
            data: (user) => Text(
              'Hi ${user.name} 👋',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        ref
            .watch(statsProvider)
            .when(
              skipLoadingOnRefresh: false,
              loading: () =>
                  const ShimmerBox(width: double.infinity, height: 80),
              error: (_, _) => RetryButton(
                label: 'Could not load totals. Tap to retry',
                onPressed: () => ref.invalidate(statsProvider),
              ),
              data: (stats) => Row(
                spacing: 10,
                children: [
                  for (final (value, label) in [
                    (stats.notes, 'Notes'),
                    (stats.tags, 'Tags'),
                    (stats.thisWeek, 'Last 7 days'),
                  ])
                    Expanded(
                      child: StatTile(value: value, label: label),
                    ),
                ],
              ),
            ),
        const SizedBox(height: 20),
        PrimaryButton(
          text: 'Add note',
          onPressed: () => NoteScreen.open(context),
        ),
        const SizedBox(height: 28),
        const Text(
          'Recent notes',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        ...notes.when(
          skipLoadingOnRefresh: false,
          loading: () => const [NoteListShimmer()],
          error: (_, _) => [
            RetryButton(
              label: 'Could not load notes. Tap to retry',
              onPressed: () => ref.invalidate(recentNotesProvider),
            ),
          ],
          data: (items) => items.isEmpty
              ? const [
                  Text(
                    'No notes yet. Add your first one.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ]
              : [
                  for (final note in items)
                    NoteCard(
                      note: note,
                      onTap: () => NoteScreen.open(context, note),
                    ),
                ],
        ),
      ],
    );
  }
}
