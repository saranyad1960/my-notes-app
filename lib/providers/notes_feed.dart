import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/api_client.dart';
import '../services/notes_api.dart';
import 'session_provider.dart';

typedef NotesFilter = ({String search, String tag});

/// Notes loaded so far in a paged list.
class NotesFeed {
  final List<Note> notes;
  final bool hasMore;

  /// Last page loaded.
  final int page;
  final bool loadingMore;
  const NotesFeed(
    this.notes, {
    required this.hasMore,
    this.page = 1,
    this.loadingMore = false,
  });
}

/// Loads notes one page at a time. Shared by Explore and Activity.
abstract class NotesFeedNotifier extends AsyncNotifier<NotesFeed> {
  late NotesFilter _filter;

  /// What to load; watch a provider here to reload when it changes.
  NotesFilter watchFilter() => (search: '', tag: '');

  @override
  Future<NotesFeed> build() async {
    _filter = watchFilter();
    final first = await _fetch(1);
    return NotesFeed(first.notes, hasMore: first.hasMore);
  }

  /// Appends the next page. Returns an error message, or null on success.
  Future<String?> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return null;
    final loading = NotesFeed(
      current.notes,
      hasMore: true,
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
              .list(token, search: filter.search, tag: filter.tag, page: page),
        );
  }
}
