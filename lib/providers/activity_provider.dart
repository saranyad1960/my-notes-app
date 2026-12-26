import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'notes_feed.dart';

/// All notes, most recently changed first, for the Activity timeline.
class ActivityNotes extends NotesFeedNotifier {}

final activityNotesProvider =
    AsyncNotifierProvider.autoDispose<ActivityNotes, NotesFeed>(
      ActivityNotes.new,
      retry: (_, _) => null,
    );
