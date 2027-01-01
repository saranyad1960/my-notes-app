import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/me_provider.dart';
import '../providers/notes_feed.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/filter_sort_sheet.dart';
import '../widgets/load_more_button.dart';
import '../widgets/note_card.dart';
import '../widgets/note_list_shimmer.dart';
import '../widgets/primary_button.dart';
import '../widgets/retry_button.dart';
import '../widgets/shimmer_box.dart';
import '../widgets/stat_tile.dart';
import 'note_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// Height kept free below the top section for search and some cards.
  static const _minListArea = 260.0;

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
      () => ref.read(notesFilterProvider.notifier).search(text),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(meProvider, AppSnackbar.onLoadError(context));
    ref.listen(notesFeedProvider, AppSnackbar.onLoadError(context));
    final filter = ref.watch(notesFilterProvider);

    // Only the cards scroll. The top section scrolls too when space is short,
    // e.g. with the keyboard open, so nothing overflows.
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: math.max(0, constraints.maxHeight - _minListArea),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: _header(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(
                  'Your notes',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: AuthTextField(
                        label: 'Search notes',
                        icon: Icons.search,
                        onChanged: _onSearch,
                        isSearch: true,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Filter & Sort',
                      onPressed: () => FilterSortSheet.show(context),
                      // The dot shows that tags or a sort order are on.
                      icon: Badge(
                        isLabelVisible:
                            filter.tags.isNotEmpty || filter.sort != null,
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        smallSize: 10,
                        child: const Icon(Icons.filter_list),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(child: _noteList(filter)),
        ],
      ),
    );
  }

  /// Greeting, totals and the add button.
  Widget _header() {
    final me = ref.watch(meProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
        ),
        const SizedBox(height: 20),
        ..._totalsSection(),
        PrimaryButton(
          text: 'Create note',
          icon: Icons.add,
          onPressed: () => NoteScreen.open(context),
        ),
      ],
    );
  }

  /// The totals come with the notes list, so its errors and retry are theirs.
  /// A search or filter doesn't change them, so they stay while it loads.
  List<Widget> _totalsSection() {
    final feed = ref.watch(notesFeedProvider);
    final stats = feed.value?.stats;
    final loading = feed.isRefreshing || (stats == null && feed.isLoading);
    if (!loading && stats == null) return const [];
    return [
      loading
          ? const ShimmerBox(width: double.infinity, height: 80)
          : _totals([
              (stats!.notes, 'Notes'),
              (stats.tags, 'Tags'),
              (stats.thisWeek, 'Last 7 days'),
            ]),
      const SizedBox(height: 20),
    ];
  }

  /// One panel with a divider between each total.
  Widget _totals(List<(int, String)> totals) => Material(
    color: Theme.of(context).colorScheme.surfaceContainer,
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (final (i, (value, label)) in totals.indexed) ...[
              if (i > 0) const VerticalDivider(width: 1),
              Expanded(
                child: StatTile(value: value, label: label),
              ),
            ],
          ],
        ),
      ),
    ),
  );

  Widget _noteList(NotesFilter filter) {
    final notes = ref.watch(notesFeedProvider);
    final colors = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      children: [
        ...notes.when(
          skipLoadingOnRefresh: false,
          loading: () => const [NoteListShimmer()],
          error: (_, _) => [
            RetryButton(
              label: 'Could not load notes. Tap to retry',
              onPressed: () => ref.invalidate(notesFeedProvider),
            ),
          ],
          data: (data) => [
            if (data.notes.isEmpty) ...[
              const SizedBox(height: 16),
              Icon(Icons.notes, size: 48, color: colors.outline),
              const SizedBox(height: 12),
              Text(
                filter.search.isEmpty && filter.tags.isEmpty
                    ? 'No notes yet. Create your first one.'
                    : 'No notes match your search.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ],
            for (final note in data.notes)
              NoteCard(note: note, onTap: () => NoteScreen.open(context, note)),
            if (data.hasMore)
              LoadMoreButton(
                isLoading: data.loadingMore,
                onLoadMore: ref.read(notesFeedProvider.notifier).loadMore,
              ),
          ],
        ),
      ],
    );
  }
}
