import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/api_client.dart';
import '../services/notes_api.dart';
import 'notes_feed.dart';
import 'notes_provider.dart';
import 'session_provider.dart';

/// Text searched for in the tag dropdown.
class TagSearchNotifier extends Notifier<String> {
  Timer? _debounce;

  @override
  String build() {
    ref.onDispose(() => _debounce?.cancel());
    return '';
  }

  /// Waits for a pause in typing so each keystroke isn't a request.
  void type(String text) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => state = text.trim(),
    );
  }

  void clear() {
    _debounce?.cancel();
    state = '';
  }
}

final tagSearchProvider =
    NotifierProvider.autoDispose<TagSearchNotifier, String>(
      TagSearchNotifier.new,
    );

/// Tags the server finds for the search text; only watched while there is some.
final tagResultsProvider = FutureProvider.autoDispose<List<NoteTag>>((ref) {
  final search = ref.watch(tagSearchProvider);
  return ref
      .read(sessionProvider.notifier)
      .authorized(
        (token) => ref.read(notesApiProvider).tags(token, search: search),
      );
}, retry: (_, _) => null);

/// Creates tags from the dropdown. True while one is being created.
class TagCreateNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  /// Returns an error message, or null on success.
  Future<String?> create(
    String name, {
    required void Function(NoteTag) onCreated,
  }) async {
    state = true;
    try {
      final tag = await ref
          .read(sessionProvider.notifier)
          .authorized(
            (token) => ref.read(notesApiProvider).createTag(token, name),
          );
      if (!ref.mounted) return null;
      onCreated(tag);
      ref.invalidate(tagsProvider);
      ref.invalidate(tagCountsProvider);
      // The list carries the tag total shown on Home.
      ref.invalidate(notesFeedProvider);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final tagCreateProvider = NotifierProvider.autoDispose<TagCreateNotifier, bool>(
  TagCreateNotifier.new,
);
