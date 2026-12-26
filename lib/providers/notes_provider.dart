import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/api_client.dart';
import '../services/notes_api.dart';
import 'activity_provider.dart';
import 'explore_provider.dart';
import 'session_provider.dart';

/// The five most recently updated notes, shown on Home.
final recentNotesProvider = FutureProvider.autoDispose<List<Note>>((ref) async {
  final page = await ref
      .read(sessionProvider.notifier)
      .authorized(ref.read(notesApiProvider).list);
  return page.notes.take(5).toList();
}, retry: (_, _) => null);

/// Totals shown on Home.
final statsProvider = FutureProvider.autoDispose<NoteStats>(
  (ref) => ref
      .read(sessionProvider.notifier)
      .authorized(ref.read(notesApiProvider).stats),
  retry: (_, _) => null,
);

enum NoteBusy { none, saving, deleting }

/// Saves and deletes notes for the note screen.
class NoteActions extends Notifier<NoteBusy> {
  @override
  NoteBusy build() => NoteBusy.none;

  /// Returns an error message, or null on success.
  Future<String?> save(Note note) => _run(
    NoteBusy.saving,
    (token) => ref.read(notesApiProvider).save(token, note),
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
      ref.invalidate(recentNotesProvider);
      ref.invalidate(exploreNotesProvider);
      ref.invalidate(tagsProvider);
      ref.invalidate(statsProvider);
      ref.invalidate(activityNotesProvider);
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
