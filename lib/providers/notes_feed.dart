import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/api_client.dart';
import '../services/notes_api.dart';
import 'session_provider.dart';

typedef NotesFilter = ({String search, Set<NoteTag> tags, NoteSort? sort});

/// What the Home list is currently filtering by.
class NotesFilterNotifier extends Notifier<NotesFilter> {
  @override
  NotesFilter build() => (search: '', tags: const {}, sort: null);

  void search(String text) =>
      state = (search: text.trim(), tags: state.tags, sort: state.sort);

  /// No [tags] shows all notes; a null [sort] keeps the default order.
  void apply({required Set<NoteTag> tags, required NoteSort? sort}) =>
      state = (search: state.search, tags: tags, sort: sort);
}

final notesFilterProvider =
    NotifierProvider.autoDispose<NotesFilterNotifier, NotesFilter>(
      NotesFilterNotifier.new,
    );

/// Notes loaded so far in a paged list.
class NotesFeed {
  final List<Note> notes;
  final bool hasMore;

  /// Totals that came with the last page.
  final NoteStats stats;

  /// Last page loaded.
  final int page;
  final bool loadingMore;
  const NotesFeed(
    this.notes, {
    required this.hasMore,
    required this.stats,
    this.page = 1,
    this.loadingMore = false,
  });
}

/// Notes matching the filter, loaded one page at a time.
class NotesFeedNotifier extends AsyncNotifier<NotesFeed> {
  late NotesFilter _filter;

  @override
  Future<NotesFeed> build() async {
    _filter = ref.watch(notesFilterProvider);
    final first = await _fetch(1);
    return NotesFeed(first.notes, hasMore: first.hasMore, stats: first.stats);
  }

  /// Appends the next page. Returns an error message, or null on success.
  Future<String?> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return null;
    final loading = NotesFeed(
      current.notes,
      hasMore: true,
      stats: current.stats,
      page: current.page,
      loadingMore: true,
    );
    state = AsyncData(loading);
    // The list can reload while we wait; the late page is then dropped.
    bool stale() => !ref.mounted || !identical(state.value, loading);
    try {
      final next = await _fetch(loading.page + 1);
      if (stale()) return null;
      // Notes added since page 1 shift the pages, so skip repeats.
      final seen = {for (final note in current.notes) note.id};
      state = AsyncData(
        NotesFeed(
          [...current.notes, ...next.notes.where((n) => !seen.contains(n.id))],
          hasMore: next.hasMore,
          stats: next.stats,
          page: loading.page + 1,
        ),
      );
      return null;
    } catch (e) {
      if (stale()) return null;
      state = AsyncData(current);
      return apiErrorMessage(e);
    }
  }

  Future<NotesPage> _fetch(int page) {
    final filter = _filter;
    return ref
        .read(sessionProvider.notifier)
        .authorized(
          (token) => ref
              .read(notesApiProvider)
              .list(
                token,
                search: filter.search,
                tagIds: [for (final tag in filter.tags) tag.id],
                sort: filter.sort,
                page: page,
              ),
        );
  }
}

final notesFeedProvider =
    AsyncNotifierProvider.autoDispose<NotesFeedNotifier, NotesFeed>(
      NotesFeedNotifier.new,
      retry: (_, _) => null,
    );
