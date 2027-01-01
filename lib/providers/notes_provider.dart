import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/api_client.dart';
import '../services/notes_api.dart';
import 'notes_feed.dart';
import 'session_provider.dart';

/// Tags offered in the filter sheet and the note screen.
final tagsProvider = FutureProvider.autoDispose<List<NoteTag>>(
  (ref) => ref
      .read(sessionProvider.notifier)
      .authorized(ref.read(notesApiProvider).tags),
  retry: (_, _) => null,
);

/// Tags with their note counts, for the profile and its tag list.
final tagCountsProvider = FutureProvider.autoDispose<List<TagCount>>(
  (ref) => ref
      .read(sessionProvider.notifier)
      .authorized(ref.read(notesApiProvider).tagCounts),
  retry: (_, _) => null,
);

/// One note, loaded when its screen opens.
final noteProvider = FutureProvider.autoDispose.family<Note, int>(
  (ref, id) => ref
      .read(sessionProvider.notifier)
      .authorized((token) => ref.read(notesApiProvider).get(token, id)),
  retry: (_, _) => null,
);

/// Tags picked on the note screen, starting from those of the note.
class NoteTagsNotifier extends Notifier<Set<NoteTag>> {
  NoteTagsNotifier(this.note);

  /// Null for a new note.
  final Note? note;

  @override
  Set<NoteTag> build() => {...?note?.tags};

  /// Picks [tag], or unpicks it if already picked.
  void toggle(NoteTag tag) =>
      state = state.contains(tag) ? state.difference({tag}) : {...state, tag};
}

final noteTagsProvider = NotifierProvider.autoDispose
    .family<NoteTagsNotifier, Set<NoteTag>, Note?>(NoteTagsNotifier.new);

enum NoteBusy { none, saving, deleting }

/// Saves and deletes notes for the note screen.
class NoteActions extends Notifier<NoteBusy> {
  @override
  NoteBusy build() => NoteBusy.none;

  /// Returns an error message, or null on success. [saved] is the note as
  /// loaded, when editing one.
  Future<String?> save(Note note, {Note? saved}) => _run(
    NoteBusy.saving,
    (token) => ref.read(notesApiProvider).save(token, note, saved: saved),
  );

  /// Returns an error message, or null on success.
  Future<String?> delete(int id) => _run(
    NoteBusy.deleting,
    (token) => ref.read(notesApiProvider).delete(token, id),
  );

  Future<String?> _run(
    NoteBusy busy,
    Future<void> Function(String token) call,
  ) async {
    state = busy;
    try {
      await ref.read(sessionProvider.notifier).authorized(call);
      ref.invalidate(notesFeedProvider);
      ref.invalidate(tagCountsProvider);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    } finally {
      if (ref.mounted) state = NoteBusy.none;
    }
  }
}

final noteActionsProvider = NotifierProvider.autoDispose<NoteActions, NoteBusy>(
  NoteActions.new,
);
