import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'api_client.dart';

/// A tag of the user's notes.
typedef NoteTag = ({int id, String name});

NoteTag _tagFromJson(Object? json) {
  final tag = json as Map<String, dynamic>;
  return (id: tag['id'] as int, name: tag['name'] as String);
}

/// A tag and the number of notes it is on.
typedef TagCount = ({NoteTag tag, int count});

/// A note owned by the logged-in user. [id] is null until it is saved.
class Note {
  final int? id;
  final String title;
  final String content;
  final List<NoteTag> tags;
  final String url;

  const Note({
    this.id,
    this.title = '',
    this.content = '',
    this.tags = const [],
    this.url = '',
  });

  factory Note.fromJson(Map<String, dynamic> json) => Note(
    id: json['id'] as int,
    title: json['title'] as String,
    content: json['content'] as String,
    tags: [for (final tag in json['tags'] as List) _tagFromJson(tag)],
    url: json['url'] as String,
  );

  /// The backend takes tags as their ids.
  Map<String, Object> toJson() => {
    'title': title,
    'content': content,
    'tags': [for (final tag in tags) tag.id],
    'url': url,
  };

  /// The fields of [toJson] that differ from [saved]. Tag order doesn't count.
  Map<String, Object> changesFrom(Note saved) => {
    if (title != saved.title) 'title': title,
    if (content != saved.content) 'content': content,
    if (!setEquals(tags.toSet(), saved.tags.toSet()))
      'tags': [for (final tag in tags) tag.id],
    if (url != saved.url) 'url': url,
  };
}

/// Order of the notes list, by the date each note was added.
enum NoteSort {
  newest('Newest to oldest', '-created_at'),
  oldest('Oldest to newest', 'created_at');

  const NoteSort(this.label, this.ordering);

  final String label;

  /// Value of the `ordering` query parameter.
  final String ordering;
}

/// Totals for all the user's notes, whatever the list is filtered by.
typedef NoteStats = ({int notes, int tags, int thisWeek});

/// One page of results from the notes list.
typedef NotesPage = ({List<Note> notes, bool hasMore, NoteStats stats});

/// Client for `/api/notes/` and `/api/tags/`.
class NotesApi {
  NotesApi(http.Client client) : _api = ApiClient(client);

  final ApiClient _api;

  /// Notes matching [search] that have any of [tagIds]. Without a [sort], the
  /// backend puts the most recently updated first.
  Future<NotesPage> list(
    String token, {
    String search = '',
    List<int> tagIds = const [],
    NoteSort? sort,
    int page = 1,
  }) async {
    final query = Uri(
      queryParameters: {
        'page': '$page',
        if (sort != null) 'ordering': sort.ordering,
        if (search.isNotEmpty) 'search': search,
        if (tagIds.isNotEmpty) 'tag': tagIds.join(','),
      },
    ).query;
    final body = await _api.send('GET', 'notes/?$query', token: token);
    final notes = [
      for (final json in body['results'] as List)
        Note.fromJson(json as Map<String, dynamic>),
    ];
    if (kDebugMode) {
      debugPrint(
        '[API] notes: ${notes.length} of ${body['count']} '
        '(tag ids: $tagIds, ordering: ${sort?.ordering}, page: $page) '
        'ids: ${[for (final note in notes) note.id]}',
      );
    }
    final stats = body['stats'] as Map<String, dynamic>;
    return (
      notes: notes,
      hasMore: body['next'] != null,
      stats: (
        notes: stats['notes'] as int,
        // One entry per tag, including tags on no note.
        tags: (stats['tags'] as List).length,
        thisWeek: stats['this_week'] as int,
      ),
    );
  }

  /// The user's tags matching [search], most used first.
  Future<List<NoteTag>> tags(String token, {String search = ''}) async => [
    for (final tag in await _tagPages(token, search)) _tagFromJson(tag),
  ];

  /// Every tag with the number of notes it is on, most used first.
  Future<List<TagCount>> tagCounts(String token) async => [
    for (final tag in await _tagPages(token, ''))
      (tag: _tagFromJson(tag), count: tag['count'] as int),
  ];

  /// All pages of `/api/tags/`.
  Future<List<Map<String, dynamic>>> _tagPages(
    String token,
    String search,
  ) async {
    final tags = <Map<String, dynamic>>[];
    var page = 1;
    Object? next;
    do {
      final query = Uri(
        queryParameters: {
          'page': '$page',
          if (search.isNotEmpty) 'search': search,
        },
      ).query;
      final body = await _api.send('GET', 'tags/?$query', token: token);
      tags.addAll((body['results'] as List).cast<Map<String, dynamic>>());
      next = body['next'];
      page++;
    } while (next != null);
    return tags;
  }

  /// Creates a tag. The backend stores its name in lowercase, without a "#".
  Future<NoteTag> createTag(String token, String name) async => _tagFromJson(
    await _api.send('POST', 'tags/', body: {'name': name}, token: token),
  );

  Future<Note> get(String token, int id) async =>
      Note.fromJson(await _api.send('GET', 'notes/$id/', token: token));

  /// Creates [note], or updates it when it already has an id. An update with
  /// the [saved] version sends only what differs from it.
  Future<void> save(String token, Note note, {Note? saved}) => _api.send(
    note.id == null ? 'POST' : 'PATCH',
    note.id == null ? 'notes/' : 'notes/${note.id}/',
    body: saved == null ? note.toJson() : note.changesFrom(saved),
    token: token,
  );

  Future<void> delete(String token, int id) =>
      _api.send('DELETE', 'notes/$id/', token: token);
}

final notesApiProvider = Provider<NotesApi>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return NotesApi(client);
});
