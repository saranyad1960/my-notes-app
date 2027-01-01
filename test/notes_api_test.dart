import 'dart:convert';

import 'package:app_frontend/services/api_client.dart';
import 'package:app_frontend/services/notes_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A backend response in its `{"status", "data"}` envelope.
http.Response _reply(Object data, [int status = 200]) => http.Response(
  jsonEncode({'status': status < 400 ? 'success' : 'error', 'data': data}),
  status,
);

const _note = {
  'id': 1,
  'title': 'Django',
  'content': '',
  'tags': [
    {'id': 1, 'name': 'django', 'created_at': '2026-12-29T09:14:59Z'},
  ],
  'url': '',
};

void main() {
  test('list sends the tag and ordering and reads the envelope', () async {
    late Uri sent;
    final api = NotesApi(
      MockClient((request) async {
        sent = request.url;
        return _reply({
          'stats': {
            'notes': 12,
            'this_week': 9,
            'tags': [
              {'id': 1, 'name': 'django', 'count': 5},
              {'id': 9, 'name': 'cold lead', 'count': 0},
            ],
          },
          'count': 1,
          'next': null,
          'results': [_note],
        });
      }),
    );

    final page = await api.list('t', tagIds: [1, 2], sort: NoteSort.oldest);

    expect(sent.queryParameters, {
      'page': '1',
      'tag': '1,2',
      'ordering': 'created_at',
    });
    expect(page.notes.single.title, 'Django');
    expect(page.hasMore, false);
    expect(page.stats, (notes: 12, tags: 2, thisWeek: 9));
  });

  test('list sends no ordering until a sort is picked', () async {
    late Uri sent;
    final api = NotesApi(
      MockClient((request) async {
        sent = request.url;
        return _reply({
          'stats': {'notes': 0, 'this_week': 0, 'tags': []},
          'count': 0,
          'next': null,
          'results': [],
        });
      }),
    );

    await api.list('t');

    expect(sent.queryParameters.containsKey('ordering'), false);
  });

  test('get reads a note with its tags', () async {
    late Uri sent;
    final api = NotesApi(
      MockClient((request) async {
        sent = request.url;
        return _reply(_note);
      }),
    );

    final note = await api.get('t', 1);

    expect(sent.path, endsWith('/notes/1/'));
    expect(note.tags, [(id: 1, name: 'django')]);
  });

  for (final (id, method) in [(null, 'POST'), (1, 'PATCH')]) {
    test('save sends tag ids with $method', () async {
      late http.Request sent;
      final api = NotesApi(
        MockClient((request) async {
          sent = request;
          return _reply(_note);
        }),
      );

      await api.save(
        't',
        Note(
          id: id,
          title: 'Django',
          tags: const [(id: 1, name: 'django'), (id: 3, name: 'web')],
        ),
      );

      expect(sent.method, method);
      expect((jsonDecode(sent.body) as Map)['tags'], [1, 3]);
    });
  }

  const saved = Note(
    id: 1,
    title: 'Django',
    content: 'body',
    tags: [(id: 1, name: 'django'), (id: 3, name: 'web')],
    url: 'https://a.com',
  );

  for (final (name, note, body) in [
    (
      'title',
      const Note(
        id: 1,
        title: 'Flask',
        content: 'body',
        // The same tags in another order are not a change.
        tags: [(id: 3, name: 'web'), (id: 1, name: 'django')],
        url: 'https://a.com',
      ),
      {'title': 'Flask'},
    ),
    (
      'tags and a cleared link',
      const Note(
        id: 1,
        title: 'Django',
        content: 'body',
        tags: [(id: 3, name: 'web')],
      ),
      {
        'tags': [3],
        'url': '',
      },
    ),
  ]) {
    test('an update sends only the changed $name', () async {
      late http.Request sent;
      final api = NotesApi(
        MockClient((request) async {
          sent = request;
          return _reply(_note);
        }),
      );

      await api.save('t', note, saved: saved);

      expect(sent.method, 'PATCH');
      expect(jsonDecode(sent.body), body);
    });
  }

  test('tags sends the search text', () async {
    late Uri sent;
    final api = NotesApi(
      MockClient((request) async {
        sent = request.url;
        return _reply({'next': null, 'results': []});
      }),
    );

    await api.tags('t', search: 'c++');

    expect(sent.queryParameters, {'page': '1', 'search': 'c++'});
  });

  test('createTag posts the name and returns the new tag', () async {
    late http.Request sent;
    final api = NotesApi(
      MockClient((request) async {
        sent = request;
        return _reply({'id': 9, 'name': 'vip3', 'count': 0}, 201);
      }),
    );

    final tag = await api.createTag('t', 'vip3');

    expect(sent.method, 'POST');
    expect(sent.url.path, endsWith('/tags/'));
    expect(jsonDecode(sent.body), {'name': 'vip3'});
    expect(tag, (id: 9, name: 'vip3'));
  });

  test('tags collects every page', () async {
    final api = NotesApi(
      MockClient((request) async {
        final first = request.url.queryParameters['page'] == '1';
        return _reply({
          'next': first ? 'more' : null,
          'results': [
            {
              'id': first ? 1 : 2,
              'name': first ? 'django' : 'flutter',
              'count': 1,
            },
          ],
        });
      }),
    );

    expect(await api.tags('t'), [
      (id: 1, name: 'django'),
      (id: 2, name: 'flutter'),
    ]);
  });

  test('tagCounts reads the note count of every tag', () async {
    final api = NotesApi(
      MockClient((request) async {
        final first = request.url.queryParameters['page'] == '1';
        return _reply({
          'next': first ? 'more' : null,
          'results': [
            {
              'id': first ? 1 : 2,
              'name': first ? 'django' : 'premium',
              'count': first ? 5 : 0,
            },
          ],
        });
      }),
    );

    expect(await api.tagCounts('t'), [
      (tag: (id: 1, name: 'django'), count: 5),
      (tag: (id: 2, name: 'premium'), count: 0),
    ]);
  });

  for (final (name, data, message) in [
    (
      'a field error',
      {
        'message': 'Please correct the errors below.',
        'errors': {
          'phone': ['Enter a valid 10-digit phone number.'],
        },
      },
      'Enter a valid 10-digit phone number.',
    ),
    (
      'a general error',
      {'message': 'Invalid page.', 'errors': <String, Object>{}},
      'Invalid page.',
    ),
  ]) {
    test('$name shows the backend message', () async {
      final api = NotesApi(MockClient((_) async => _reply(data, 400)));

      await expectLater(
        api.list('t'),
        throwsA(
          isA<ApiException>().having((e) => e.message, 'message', message),
        ),
      );
    });
  }
}
