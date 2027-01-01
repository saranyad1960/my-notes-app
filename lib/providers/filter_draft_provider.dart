import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/notes_api.dart';
import 'notes_feed.dart';

enum FilterTab { tags, sort }

/// What is picked in the filter sheet but not applied yet.
typedef FilterDraft = ({FilterTab tab, Set<NoteTag> tags, NoteSort? sort});

/// Starts from the applied filter each time the sheet opens, so closing the
/// sheet without applying drops the changes.
class FilterDraftNotifier extends Notifier<FilterDraft> {
  @override
  FilterDraft build() {
    final applied = ref.read(notesFilterProvider);
    return (tab: FilterTab.tags, tags: applied.tags, sort: applied.sort);
  }

  void openTab(FilterTab tab) =>
      state = (tab: tab, tags: state.tags, sort: state.sort);

  /// Picks [tag], or unpicks it if already picked.
  void toggleTag(NoteTag tag) => state = (
    tab: state.tab,
    tags: state.tags.contains(tag)
        ? state.tags.difference({tag})
        : {...state.tags, tag},
    sort: state.sort,
  );

  void selectSort(NoteSort sort) =>
      state = (tab: state.tab, tags: state.tags, sort: sort);

  void clear() => state = (tab: state.tab, tags: const {}, sort: null);

  void clearSort() => state = (tab: state.tab, tags: state.tags, sort: null);

  void apply() => ref
      .read(notesFilterProvider.notifier)
      .apply(tags: state.tags, sort: state.sort);
}

final filterDraftProvider =
    NotifierProvider.autoDispose<FilterDraftNotifier, FilterDraft>(
      FilterDraftNotifier.new,
    );
