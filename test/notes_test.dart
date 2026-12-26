import 'dart:async';

import 'package:app_frontend/main.dart';
import 'package:app_frontend/providers/session_provider.dart';
import 'package:app_frontend/services/auth_api.dart';
import 'package:app_frontend/services/notes_api.dart';
import 'package:app_frontend/services/token_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _MemoryStorage extends TokenStorage {
  AuthTokens? tokens = const AuthTokens('fresh', 'r1');

  @override
  Future<void> save(AuthTokens value) async => tokens = value;

  @override
  Future<void> clear() async => tokens = null;
}

class _FakeAuthApi extends AuthApi {
  _FakeAuthApi() : super(http.Client());

  int refreshes = 0;

  @override
  Future<AuthUser> me(String token) async {
    if (token == 'old') throw const ApiException('Token expired', 401);
    return const AuthUser('Asha', 'a@b.com', '9876543210');
  }

  /// Like the backend, a refresh token works only once.
  @override
  Future<AuthTokens> refresh(String refreshToken) async {
    if (refreshes++ > 0) throw const ApiException('Blacklisted', 401);
    return const AuthTokens('fresh', 'r2');
  }
}

class _FakeNotesApi extends NotesApi {
  _FakeNotesApi([List<Note>? notes])
    : notes = notes ?? [],
      super(http.Client());

  final List<Note> notes;
  String? failWith;
  String? failList;

  /// Holds back the 401 for the old token until completed.
  Completer<void>? lateReply;

  static const pageSize = 20;

  @override
  Future<NoteStats> stats(String token) async =>
      (notes: 0, tags: 0, thisWeek: 0);

  @override
  Future<NotesPage> list(
    String token, {
    String search = '',
    String tag = '',
    int page = 1,
  }) async {
    if (token == 'old') {
      await lateReply?.future;
      throw const ApiException('Token expired', 401);
    }
    if (failList != null) throw ApiException(failList!, 500);
    final found = [
      for (final n in notes)
        if (n.title.toLowerCase().contains(search.toLowerCase()) &&
            (tag.isEmpty || n.tags.split(',').contains(tag)))
          n,
    ];
    return (
      notes: found.skip((page - 1) * pageSize).take(pageSize).toList(),
      hasMore: found.length > page * pageSize,
    );
  }

  @override
  Future<List<String>> tags(String token) async => {
    for (final n in notes)
      if (token != 'old') ...n.tags.split(',').where((t) => t.isNotEmpty),
  }.toList();

  @override
  Future<void> save(String token, Note note) async {
    if (failWith != null) throw ApiException(failWith!, 400);
    notes.removeWhere((n) => n.id == note.id);
    notes.insert(
      0,
      Note(id: note.id ?? 99, title: note.title, content: note.content),
    );
  }

  @override
  Future<void> delete(String token, int id) async =>
      notes.removeWhere((n) => n.id == id);
}

Future<void> _settle(WidgetTester tester) async {
  // pumpAndSettle never ends: the background animation repeats forever.
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}

Future<void> _pump(
  WidgetTester tester,
  _FakeNotesApi notes, {
  _MemoryStorage? storage,
  _FakeAuthApi? auth,
}) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = storage ?? _MemoryStorage();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authApiProvider.overrideWithValue(auth ?? _FakeAuthApi()),
        notesApiProvider.overrideWithValue(notes),
        tokenStorageProvider.overrideWithValue(store),
        initialTokensProvider.overrideWithValue(store.tokens),
      ],
      child: const AuthApp(),
    ),
  );
  await _settle(tester);
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

/// The note screen's first field. It has a hint, not a label, so the text
/// to find disappears once something is typed.
Finder get _noteTitle => find.byType(TextFormField).first;

void main() {
  testWidgets('home lists only the five most recent notes', (tester) async {
    await _pump(
      tester,
      _FakeNotesApi([for (var i = 1; i <= 7; i++) Note(id: i, title: 'N$i')]),
    );

    expect(find.text('N5'), findsOneWidget);
    expect(find.text('N6'), findsNothing);
  });

  testWidgets('home explains an empty list', (tester) async {
    await _pump(tester, _FakeNotesApi());

    expect(find.text('No notes yet. Add your first one.'), findsOneWidget);
  });

  testWidgets('add, edit and delete a note', (tester) async {
    await _pump(tester, _FakeNotesApi());

    await tester.tap(find.text('Add note'));
    await _settle(tester);
    expect(find.text('Enter a title'), findsOneWidget);
    for (final heading in ['Title', 'Content', 'Tags', 'Link']) {
      expect(find.text(heading), findsOneWidget, reason: heading);
    }
    await tester.enterText(_noteTitle, 'Django');
    await tester.tap(find.text('Save'));
    await _settle(tester);
    expect(find.text('Django'), findsOneWidget);

    await tester.tap(find.text('Django'));
    await _settle(tester);
    await tester.enterText(_noteTitle, 'Flutter');
    await tester.tap(find.text('Save'));
    await _settle(tester);
    expect(find.text('Flutter'), findsOneWidget);
    expect(find.text('Django'), findsNothing);

    await tester.tap(find.text('Flutter'));
    await _settle(tester);
    await tester.tap(find.byTooltip('Delete note'));
    await _settle(tester);
    await tester.tap(find.text('Delete'));
    await _settle(tester);
    expect(find.text('No notes yet. Add your first one.'), findsOneWidget);
  });

  testWidgets('empty note is not sent', (tester) async {
    final api = _FakeNotesApi();
    await _pump(tester, api);

    await tester.tap(find.text('Add note'));
    await _settle(tester);
    await tester.tap(find.text('Save'));
    await _settle(tester);

    expect(find.text('Add a title, content or link.'), findsOneWidget);
    expect(api.notes, isEmpty);
  });

  testWidgets('save failure shows a red snackbar and keeps the text', (
    tester,
  ) async {
    await _pump(tester, _FakeNotesApi()..failWith = 'Enter a valid URL.');

    await tester.tap(find.text('Add note'));
    await _settle(tester);
    await tester.enterText(_noteTitle, 'Keep me');
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final bar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(bar.backgroundColor, const Color(0xFFD32F2F));
    expect(find.text('Enter a valid URL.'), findsOneWidget);
    expect(find.text('Keep me'), findsOneWidget);
  });

  testWidgets('a late 401 does not spend the refresh token twice', (
    tester,
  ) async {
    final late = Completer<void>();
    final storage = _MemoryStorage()..tokens = const AuthTokens('old', 'r1');
    final auth = _FakeAuthApi();
    await _pump(
      tester,
      _FakeNotesApi([const Note(id: 1, title: 'N1')])..lateReply = late,
      storage: storage,
      auth: auth,
    );

    late.complete();
    await _settle(tester);

    expect(auth.refreshes, 1);
    expect(storage.tokens?.refresh, 'r2');
    expect(find.text('N1'), findsOneWidget);
  });

  Future<void> openExplore(WidgetTester tester) async {
    await tester.tap(find.text('Explore').last);
    await _settle(tester);
  }

  // Home stays mounted behind Explore, so look only at visible widgets.
  testWidgets('explore searches by text', (tester) async {
    await _pump(
      tester,
      _FakeNotesApi(const [
        Note(id: 1, title: 'Django'),
        Note(id: 2, title: 'Flutter'),
      ]),
    );
    await openExplore(tester);

    await tester.enterText(_field('Search notes'), 'flu');
    await _settle(tester);
    expect(find.text('Flutter'), findsOneWidget);
    expect(find.text('Django'), findsNothing);

    await tester.enterText(_field('Search notes'), 'zzz');
    await _settle(tester);
    expect(find.text('No notes match your search.'), findsOneWidget);
  });

  testWidgets('explore filters by tag chip and clears on second tap', (
    tester,
  ) async {
    await _pump(
      tester,
      _FakeNotesApi(const [
        Note(id: 1, title: 'Django', tags: 'python'),
        Note(id: 2, title: 'Flutter', tags: 'dart'),
      ]),
    );
    await openExplore(tester);

    await tester.tap(find.widgetWithText(FilterChip, 'dart'));
    await _settle(tester);
    expect(find.text('Flutter'), findsOneWidget);
    expect(find.text('Django'), findsNothing);

    await tester.tap(find.widgetWithText(FilterChip, 'dart'));
    await _settle(tester);
    expect(find.text('Django'), findsOneWidget);
  });

  testWidgets('explore loads older notes on request', (tester) async {
    await _pump(
      tester,
      _FakeNotesApi([for (var i = 1; i <= 25; i++) Note(id: i, title: 'N$i')]),
    );
    await openExplore(tester);
    // The first Scrollable is the list itself; the search box has one too.
    final list = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;

    await tester.scrollUntilVisible(
      find.text('Load more'),
      400,
      scrollable: list,
    );
    await tester.tap(find.text('Load more'));
    await _settle(tester);
    await tester.scrollUntilVisible(find.text('N25'), 400, scrollable: list);

    expect(find.text('N25'), findsOneWidget);
    expect(find.text('Load more'), findsNothing);
  });

  testWidgets('explore load failure shows a retry and a red snackbar', (
    tester,
  ) async {
    final api = _FakeNotesApi(const [Note(id: 1, title: 'Django')]);
    await _pump(tester, api);
    api.failList = 'Server down';
    await openExplore(tester);

    expect(find.text('Could not load notes. Tap to retry'), findsOneWidget);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      const Color(0xFFD32F2F),
    );

    api.failList = null;
    await tester.tap(find.text('Could not load notes. Tap to retry'));
    await _settle(tester);
    expect(find.text('Django'), findsOneWidget);
  });
}
