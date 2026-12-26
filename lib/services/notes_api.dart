import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'api_client.dart';

/// A note owned by the logged-in user. [id] is null until it is saved.
class Note {
  final int? id;
  final String title;
  final String content;

  /// Comma-separated.
  final String tags;
  final String url;

  /// Local time; null until saved.
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Note({
    this.id,
    this.title = '',
    this.content = '',
    this.tags = '',
    this.url = '',
    this.createdAt,
    this.updatedAt,
  });

  factory Note.fromJson(Map<String, dynamic> json) => Note(
    id: json['id'] as int,
    title: json['title'] as String,
    content: json['content'] as String,
    tags: json['tags'] as String,
    url: json['url'] as String,
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    updatedAt: DateTime.parse(json['updated_at'] as String).toLocal(),
  );

  Map<String, String> toJson() => {
    'title': title,
    'content': content,
    'tags': tags,
    'url': url,
  };
}

/// One page of results from the notes list.
typedef NotesPage = ({List<Note> notes, bool hasMore});

/// Totals shown on Home.
typedef NoteStats = ({int notes, int tags, int thisWeek});

/// Client for `/api/notes/`, `/api/tags/` and `/api/stats/`.
class NotesApi {
  NotesApi(http.Client client) : _api = ApiClient(client);

  final ApiClient _api;

  /// Notes matching [search] and [tag], most recently updated first.
  Future<NotesPage> list(
    String token, {
    String search = '',
    String tag = '',
    int page = 1,
  }) async {
    final query = Uri(
      queryParameters: {
        'page': '$page',
        if (search.isNotEmpty) 'search': search,
        if (tag.isNotEmpty) 'tag': tag,
      },
    ).query;
    final body = await _api.send('GET', 'notes/?$query', token: token);
    return (
      notes: [
        for (final json in body['results'] as List)
          Note.fromJson(json as Map<String, dynamic>),
      ],
      hasMore: body['next'] != null,
    );
  }

  /// Tag names in use, most used first.
  Future<List<String>> tags(String token) async {
    final body = await _api.send('GET', 'tags/', token: token);
    return [for (final tag in body['tags'] as List) tag['name'] as String];
  }

  Future<NoteStats> stats(String token) async {
    final body = await _api.send('GET', 'stats/', token: token);
    return (
      notes: body['notes'] as int,
      tags: body['tags'] as int,
      thisWeek: body['this_week'] as int,
    );
  }

  /// Creates [note], or updates it when it already has an id.
  Future<void> save(String token, Note note) => _api.send(
    note.id == null ? 'POST' : 'PATCH',
    note.id == null ? 'notes/' : 'notes/${note.id}/',
    body: note.toJson(),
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
