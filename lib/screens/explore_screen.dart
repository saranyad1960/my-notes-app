import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/explore_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/load_more_button.dart';
import '../widgets/note_card.dart';
import '../widgets/note_list_shimmer.dart';
import '../widgets/retry_button.dart';
import '../widgets/shimmer_box.dart';
import 'note_screen.dart';

/// Searches all notes by text and tag.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// Waits for a pause in typing so each keystroke isn't a request.
  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => ref.read(exploreFilterProvider.notifier).search(text),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(tagsProvider, AppSnackbar.onLoadError(context));
    ref.listen(exploreNotesProvider, AppSnackbar.onLoadError(context));
    final filter = ref.watch(exploreFilterProvider);
    final results = ref.watch(exploreNotesProvider);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Explore',
          style: TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        AuthTextField(
          label: 'Search notes',
          icon: Icons.search,
          onChanged: _onSearch,
        ),
        const SizedBox(height: 12),
        _tagChips(filter.tag),
        const SizedBox(height: 12),
        ...results.when(
          skipLoadingOnRefresh: false,
          loading: () => const [NoteListShimmer()],
          error: (_, _) => [
            RetryButton(
              label: 'Could not load notes. Tap to retry',
              onPressed: () => ref.invalidate(exploreNotesProvider),
            ),
          ],
          data: (data) => [
            if (data.notes.isEmpty)
              Text(
                filter.search.isEmpty && filter.tag.isEmpty
                    ? 'No notes yet. Add one from Home.'
                    : 'No notes match your search.',
                style: const TextStyle(color: Colors.white70),
              ),
            for (final note in data.notes)
              NoteCard(note: note, onTap: () => NoteScreen.open(context, note)),
            if (data.hasMore)
              LoadMoreButton(
                isLoading: data.loadingMore,
                onLoadMore: ref.read(exploreNotesProvider.notifier).loadMore,
              ),
          ],
        ),
      ],
    );
  }

  Widget _tagChips(String selected) => ref
      .watch(tagsProvider)
      .when(
        skipLoadingOnRefresh: false,
        loading: () => const Align(
          alignment: Alignment.centerLeft,
          child: ShimmerBox(width: 220, height: 32),
        ),
        error: (_, _) => RetryButton(
          label: 'Could not load tags. Tap to retry',
          onPressed: () => ref.invalidate(tagsProvider),
        ),
        data: (tags) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            // Keep the selected chip even if its last note was removed,
            // otherwise the filter could not be cleared.
            for (final tag in {...tags, if (selected.isNotEmpty) selected})
              FilterChip(
                label: Text(tag),
                selected: tag == selected,
                selectedColor: AppColors.violet,
                backgroundColor: Colors.white.withValues(alpha: 0.12),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                labelStyle: const TextStyle(color: Colors.white),
                checkmarkColor: Colors.white,
                onSelected: (_) =>
                    ref.read(exploreFilterProvider.notifier).toggleTag(tag),
              ),
          ],
        ),
      );
}
