import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/notes_api.dart';
import 'notes_feed.dart';
import 'session_provider.dart';

/// What Explore is currently filtering by.
class ExploreFilterNotifier extends Notifier<NotesFilter> {
  @override
  NotesFilter build() => (search: '', tag: '');

  void search(String text) => state = (search: text.trim(), tag: state.tag);

  /// Selects [tag], or clears it when already selected.
  void toggleTag(String tag) =>
      state = (search: state.search, tag: state.tag == tag ? '' : tag);
}

final exploreFilterProvider =
    NotifierProvider.autoDispose<ExploreFilterNotifier, NotesFilter>(
      ExploreFilterNotifier.new,
    );

final tagsProvider = FutureProvider.autoDispose<List<String>>(
  (ref) => ref
      .read(sessionProvider.notifier)
      .authorized(ref.read(notesApiProvider).tags),
  retry: (_, _) => null,
);

/// Notes matching the Explore filter.
class ExploreNotes extends NotesFeedNotifier {
  @override
  NotesFilter watchFilter() => ref.watch(exploreFilterProvider);
}

final exploreNotesProvider =
    AsyncNotifierProvider.autoDispose<ExploreNotes, NotesFeed>(
      ExploreNotes.new,
      retry: (_, _) => null,
    );
