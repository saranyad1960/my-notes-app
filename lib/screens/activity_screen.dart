import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/activity_provider.dart';
import '../services/notes_api.dart';
import '../utils/dates.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/load_more_button.dart';
import '../widgets/note_card.dart';
import '../widgets/note_list_shimmer.dart';
import '../widgets/retry_button.dart';
import 'note_screen.dart';

/// Timeline of added and edited notes, grouped by day.
class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(activityNotesProvider, AppSnackbar.onLoadError(context));
    final feed = ref.watch(activityNotesProvider);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Activity',
          style: TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        ...feed.when(
          skipLoadingOnRefresh: false,
          loading: () => const [NoteListShimmer()],
          error: (_, _) => [
            RetryButton(
              label: 'Could not load activity. Tap to retry',
              onPressed: () => ref.invalidate(activityNotesProvider),
            ),
          ],
          data: (data) => [
            if (data.notes.isEmpty)
              const Text(
                'No activity yet. Add a note from Home.',
                style: TextStyle(color: Colors.white70),
              ),
            ..._timeline(context, data.notes),
            if (data.hasMore)
              LoadMoreButton(
                isLoading: data.loadingMore,
                onLoadMore: ref.read(activityNotesProvider.notifier).loadMore,
              ),
          ],
        ),
      ],
    );
  }

  /// Cards with a heading wherever the day changes.
  List<Widget> _timeline(BuildContext context, List<Note> notes) {
    final now = DateTime.now();
    final items = <Widget>[];
    String? day;
    for (final note in notes) {
      // The list API always returns both timestamps.
      final changed = note.updatedAt!;
      final label = dayLabel(changed, now);
      if (label != day) {
        day = label;
        items.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 10),
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }
      // Both stamps are set separately on creation, so allow a small gap.
      final edited =
          changed.difference(note.createdAt!) > const Duration(seconds: 1);
      items.add(
        NoteCard(
          note: note,
          caption: '${edited ? 'Edited' : 'Added'} · ${timeLabel(changed)}',
          onTap: () => NoteScreen.open(context, note),
        ),
      );
    }
    return items;
  }
}
