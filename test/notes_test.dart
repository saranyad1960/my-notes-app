import 'dart:async';

import 'package:app_frontend/main.dart';
import 'package:app_frontend/providers/session_provider.dart';
import 'package:app_frontend/services/auth_api.dart';
import 'package:app_frontend/services/notes_api.dart';
import 'package:app_frontend/services/token_storage.dart';
import 'package:app_frontend/widgets/shimmer_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

const _python = (id: 1, name: 'python');
const _dart = (id: 2, name: 'dart');
const _home = (id: 3, name: 'home');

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
  String? failTags;
  String? failGet;

  /// Holds back the tag list until completed.
  Completer<void>? slowTags;

  /// Tags the user has, on top of those on [notes].
  List<NoteTag> knownTags = const [];

  /// Holds back the 401 for the old token until completed.
  Completer<void>? lateReply;

  static const pageSize = 20;

  @override
  Future<NotesPage> list(
    String token, {
    String search = '',
    List<int> tagIds = const [],
    NoteSort? sort,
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
            (tagIds.isEmpty || n.tags.any((t) => tagIds.contains(t.id))))
          n,
    ];
    if (sort == NoteSort.oldest) found.sort((a, b) => a.id!.compareTo(b.id!));
    return (
      notes: found.skip((page - 1) * pageSize).take(pageSize).toList(),
      hasMore: found.length > page * pageSize,
      stats: (notes: notes.length, tags: 0, thisWeek: 0),
    );
  }

  @override
  Future<List<NoteTag>> tags(String token, {String search = ''}) async {
    await slowTags?.future;
    if (failTags != null) throw ApiException(failTags!, 500);
    if (search.isNotEmpty) searches.add(search);
    return {
          ...knownTags,
          ...created,
          for (final n in notes) ...n.tags,
        } // Like the backend, a leading "#" is ignored.
        .where(
          (tag) => tag.name.contains(
            search.toLowerCase().replaceFirst(RegExp('^#'), ''),
          ),
        )
        .toList();
  }

  final searches = <String>[];
  final created = <NoteTag>[];
  String? failCreate;

  @override
  Future<NoteTag> createTag(String token, String name) async {
    if (failCreate != null) throw ApiException(failCreate!, 400);
    final tag = (id: 50 + created.length, name: name.toLowerCase());
    created.add(tag);
    return tag;
  }

  @override
  Future<Note> get(String token, int id) async {
    if (failGet != null) throw ApiException(failGet!, 500);
    return notes.firstWhere((n) => n.id == id);
  }

  /// The fields each update would send.
  final patches = <Map<String, Object>>[];

  @override
  Future<void> save(String token, Note note, {Note? saved}) async {
    if (failWith != null) throw ApiException(failWith!, 400);
    if (saved != null) patches.add(note.changesFrom(saved));
    notes.removeWhere((n) => n.id == note.id);
    notes.insert(
      0,
      Note(
        id: note.id ?? 99,
        title: note.title,
        content: note.content,
        tags: note.tags,
      ),
    );
  }

  @override
  Future<void> delete(String token, int id) async =>
      notes.removeWhere((n) => n.id == id);
}

Future<void> _settle(WidgetTester tester) async {
  // pumpAndSettle never ends while a shimmer is on screen.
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

/// The text in the content editor.
String _content(WidgetTester tester) => tester
    .widget<QuillEditor>(find.byType(QuillEditor))
    .controller
    .document
    .toPlainText();

void main() {
  testWidgets('bottom bar has only Home and Profile', (tester) async {
    await _pump(tester, _FakeNotesApi());

    expect(find.byType(NavigationDestination), findsNWidgets(2));
    expect(find.text('Explore'), findsNothing);
    expect(find.text('Activity'), findsNothing);
  });

  testWidgets('home explains an empty list', (tester) async {
    await _pump(tester, _FakeNotesApi());

    expect(find.text('No notes yet. Create your first one.'), findsOneWidget);
    // The button reads "+ Create note".
    expect(find.text('Create note'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsOneWidget);
  });

  testWidgets('add, edit and delete a note', (tester) async {
    await _pump(tester, _FakeNotesApi());

    await tester.tap(find.text('Create note'));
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
    expect(find.text('No notes yet. Create your first one.'), findsOneWidget);
  });

  testWidgets('tags are picked from a dropdown and saved', (tester) async {
    final api = _FakeNotesApi()..knownTags = const [_python, _dart];
    await _pump(tester, api);
    await tester.tap(find.text('Create note'));
    await _settle(tester);
    await tester.enterText(_noteTitle, 'Django');

    await tester.tap(find.text('Select tags'));
    await _settle(tester);
    // The list opens under the field, as wide as it.
    final field = tester.getRect(find.byType(InputDecorator).at(1));
    final option = tester.getRect(
      find.widgetWithText(CheckboxListTile, 'python'),
    );
    expect(option.top, greaterThanOrEqualTo(field.bottom));
    expect(option.width, closeTo(field.width, 2));

    await tester.tap(find.widgetWithText(CheckboxListTile, 'python'));
    await tester.tap(find.widgetWithText(CheckboxListTile, 'dart'));
    await _settle(tester);
    // The field counts them once there is more than one.
    expect(find.text('Selected tags (2)'), findsOneWidget);

    await tester.tap(find.widgetWithText(CheckboxListTile, 'dart'));
    await _settle(tester);
    // With one left, the field names it (the other match is its list row).
    expect(find.text('Selected tags (2)'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(InputDecorator),
        matching: find.text('python'),
      ),
      findsWidgets,
    );
    expect(find.byType(InputChip), findsNothing);

    await tester.tap(find.text('Save'));
    await _settle(tester);
    expect(api.notes.single.tags, [_python]);
  });

  testWidgets('a note that fails to load shows retry and a red snackbar', (
    tester,
  ) async {
    final api = _FakeNotesApi(const [
      Note(id: 1, title: 'Django', content: 'Models', tags: [_python]),
    ])..failGet = 'Server down';
    await _pump(tester, api);
    await tester.tap(find.text('Django'));
    await _settle(tester);

    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      const Color(0xFFD32F2F),
    );
    api.failGet = null;
    await tester.tap(find.text('Could not load the note. Tap to retry'));
    await _settle(tester);
    expect(_content(tester), 'Models\n');
    expect(find.text('python'), findsOneWidget);
  });

  testWidgets('the note screen shimmers until tags have loaded', (
    tester,
  ) async {
    final api = _FakeNotesApi(const [Note(id: 1, title: 'Django')]);
    await _pump(tester, api);

    for (final (open, heading) in [
      ('Create note', 'Create note'),
      ('Django', 'Edit note'),
    ]) {
      final slow = api.slowTags = Completer<void>();
      await tester.tap(find.text(open));
      await _settle(tester);
      expect(find.text(heading), findsOneWidget);
      expect(find.byType(ShimmerBox), findsWidgets);
      expect(find.byType(TextFormField), findsNothing);

      slow.complete();
      await _settle(tester);
      expect(find.byType(ShimmerBox), findsNothing);
      expect(find.byType(TextFormField), findsWidgets);

      await tester.pageBack();
      await _settle(tester);
    }
  });

  testWidgets('a tag failure still shows the form and keeps typed text', (
    tester,
  ) async {
    final api = _FakeNotesApi()..failTags = 'Server down';
    await _pump(tester, api);
    await tester.tap(find.text('Create note'));
    await _settle(tester);

    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      const Color(0xFFD32F2F),
    );
    await tester.enterText(_noteTitle, 'Keep me');
    api.failTags = null;
    await tester.tap(find.text('Could not load tags. Tap to retry'));
    await _settle(tester);
    expect(find.text('Keep me'), findsOneWidget);
  });

  Future<_FakeNotesApi> openTagList(WidgetTester tester) async {
    final api = _FakeNotesApi()..knownTags = const [_python, _dart];
    await _pump(tester, api);
    await tester.tap(find.text('Create note'));
    await _settle(tester);
    await tester.tap(find.text('Select tags'));
    await _settle(tester);
    return api;
  }

  Finder tagRow(String name) => find.widgetWithText(CheckboxListTile, name);

  testWidgets('the tag list is searched on the server', (tester) async {
    final api = await openTagList(tester);

    await tester.enterText(_field('Search tags'), 'pyt');
    await _settle(tester);

    expect(api.searches, ['pyt']);
    expect(tagRow('python'), findsOneWidget);
    expect(tagRow('dart'), findsNothing);
    expect(find.text('create "pyt"'), findsOneWidget);
  });

  testWidgets('an existing tag name offers no create row', (tester) async {
    await openTagList(tester);

    await tester.enterText(_field('Search tags'), ' #Python ');
    await _settle(tester);

    expect(tagRow('python'), findsOneWidget);
    expect(find.textContaining('create "'), findsNothing);
  });

  testWidgets('a missing tag can be created and is selected', (tester) async {
    final api = await openTagList(tester);

    await tester.enterText(_field('Search tags'), 'vip3');
    await _settle(tester);
    await tester.tap(find.text('create "vip3"'));
    await _settle(tester);

    expect(api.created.single.name, 'vip3');
    expect(tester.widget<CheckboxListTile>(tagRow('vip3')).value, true);
    // The search is cleared, so the other tags are back.
    expect(tagRow('dart'), findsOneWidget);

    await tester.enterText(_noteTitle, 'Django');
    await tester.tap(find.text('Save'));
    await _settle(tester);
    expect(api.notes.single.tags.map((tag) => tag.name), ['vip3']);
  });

  testWidgets('a failed tag create shows a red snackbar', (tester) async {
    final api = await openTagList(tester);
    api.failCreate = 'A tag cannot contain a comma.';

    await tester.enterText(_field('Search tags'), 'a,b');
    await _settle(tester);
    await tester.tap(find.text('create "a,b"'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      const Color(0xFFD32F2F),
    );
    expect(find.text('A tag cannot contain a comma.'), findsOneWidget);
    expect(find.text('create "a,b"'), findsOneWidget);
  });

  testWidgets('content is formatted with the toolbar', (tester) async {
    final api = _FakeNotesApi([
      const Note(id: 1, title: 'Django', content: 'Set **DEBUG** off'),
    ]);
    await _pump(tester, api);
    // The list shows the text without its symbols.
    expect(find.text('Set DEBUG off'), findsOneWidget);

    await tester.tap(find.text('Django'));
    await _settle(tester);
    expect(_content(tester), 'Set DEBUG off\n');

    await tester.tap(find.byTooltip('Bulleted list'));
    await _settle(tester);
    await tester.tap(find.text('Save'));
    await _settle(tester);
    expect(api.notes.single.content, '- Set **DEBUG** off');
  });

  testWidgets('editing sends only what was changed', (tester) async {
    // Saved elsewhere, the editor would number this list from 1.
    final api = _FakeNotesApi([
      const Note(id: 5, title: 'Shop', content: '3. milk', tags: [_home]),
    ]);
    await _pump(tester, api);

    await tester.tap(find.text('Shop'));
    await _settle(tester);
    await tester.tap(find.text('Save'));
    await _settle(tester);
    expect(api.patches, isEmpty);
    expect(find.text('Edit note'), findsNothing);

    await tester.tap(find.text('Shop'));
    await _settle(tester);
    await tester.enterText(find.byType(TextFormField).first, 'Market');
    await tester.tap(find.text('Save'));
    await _settle(tester);
    expect(api.patches, [
      {'title': 'Market'},
    ]);
  });

  testWidgets('empty note is not sent', (tester) async {
    final api = _FakeNotesApi();
    await _pump(tester, api);

    await tester.tap(find.text('Create note'));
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

    await tester.tap(find.text('Create note'));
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

  testWidgets('home searches by text', (tester) async {
    await _pump(
      tester,
      _FakeNotesApi(const [
        Note(id: 1, title: 'Django'),
        Note(id: 2, title: 'Flutter'),
      ]),
    );

    await tester.enterText(_field('Search notes'), 'flu');
    await _settle(tester);
    expect(find.text('Flutter'), findsOneWidget);
    expect(find.text('Django'), findsNothing);

    await tester.enterText(_field('Search notes'), 'zzz');
    await _settle(tester);
    expect(find.text('No notes match your search.'), findsOneWidget);
  });

  const tagged = [
    Note(id: 1, title: 'Django', tags: [_python]),
    Note(id: 2, title: 'Flutter', tags: [_dart]),
  ];

  Future<void> openTags(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Filter & Sort'));
    await _settle(tester);
  }

  Finder chip(String label) => find.widgetWithText(InputChip, label);

  Finder box(String label) => find.widgetWithText(CheckboxListTile, label);

  bool? ticked(WidgetTester tester, String label) =>
      tester.widget<CheckboxListTile>(box(label)).value;

  Finder radio(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((w) => w is RadioListTile),
  );

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await _settle(tester);
  }

  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testWidgets('apply filters by the picked tag', (tester) async {
    await _pump(tester, _FakeNotesApi(tagged));
    await openTags(tester);
    await tapAndSettle(tester, box('dart'));

    // Nothing changes until Apply.
    expect(find.byType(BottomSheet), findsOneWidget);
    await tapAndSettle(tester, find.text('Apply'));

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Flutter'), findsOneWidget);
    expect(find.text('Django'), findsNothing);

    await openTags(tester);
    await tapAndSettle(tester, find.text('Clear all'));
    await tapAndSettle(tester, find.text('Apply'));
    expect(find.text('Django'), findsOneWidget);
  });

  testWidgets('apply uses the tag and sort order together', (tester) async {
    await _pump(
      tester,
      _FakeNotesApi(const [
        Note(id: 2, title: 'Newer', tags: [_dart]),
        Note(id: 1, title: 'Older', tags: [_dart]),
        Note(id: 3, title: 'Other', tags: [_python]),
      ]),
    );
    await openTags(tester);
    await tapAndSettle(tester, box('dart'));
    await tapAndSettle(tester, find.text('Sort'));
    await tapAndSettle(tester, radio('Oldest to newest'));
    await tapAndSettle(tester, find.text('Apply'));

    expect(find.text('Other'), findsNothing);
    expect(top(tester, 'Older'), lessThan(top(tester, 'Newer')));

    // The sheet reopens showing what is applied.
    await openTags(tester);
    expect(ticked(tester, 'dart'), true);
  });

  testWidgets('several tags can be picked and unpicked', (tester) async {
    await _pump(
      tester,
      _FakeNotesApi(const [
        Note(id: 1, title: 'Django', tags: [_python]),
        Note(id: 2, title: 'Flutter', tags: [_dart]),
        Note(id: 3, title: 'Cooking', tags: [_home]),
      ]),
    );
    await openTags(tester);
    await tapAndSettle(tester, box('python'));
    await tapAndSettle(tester, box('dart'));
    expect(chip('python'), findsOneWidget);
    expect(chip('dart'), findsOneWidget);
    await tapAndSettle(tester, find.text('Apply'));

    expect(find.text('Django'), findsOneWidget);
    expect(find.text('Flutter'), findsOneWidget);
    expect(find.text('Cooking'), findsNothing);

    await openTags(tester);
    await tapAndSettle(tester, box('python'));
    expect(ticked(tester, 'python'), false);
    expect(chip('python'), findsNothing);
    await tapAndSettle(tester, find.text('Apply'));

    expect(find.text('Django'), findsNothing);
    expect(find.text('Flutter'), findsOneWidget);
  });

  testWidgets('cancel keeps the earlier selection', (tester) async {
    await _pump(tester, _FakeNotesApi(tagged));
    await openTags(tester);
    await tapAndSettle(tester, box('dart'));
    await tapAndSettle(tester, find.text('Cancel'));

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Django'), findsOneWidget);
    expect(find.text('Flutter'), findsOneWidget);
  });

  testWidgets('nothing is selected at first', (tester) async {
    await _pump(tester, _FakeNotesApi(tagged));
    await openTags(tester);
    expect(find.text('All notes'), findsNothing);
    expect(ticked(tester, 'python'), false);
    expect(ticked(tester, 'dart'), false);

    await tapAndSettle(tester, find.text('Sort'));
    expect(
      tester
          .widget<RadioGroup<NoteSort>>(find.byType(RadioGroup<NoteSort>))
          .groupValue,
      isNull,
    );

    // Newest first is now a choice like any other, so it gets a chip.
    await tapAndSettle(tester, radio('Newest to oldest'));
    expect(chip('Newest to oldest'), findsOneWidget);
  });

  testWidgets('the tag list says when there are no tags', (tester) async {
    await _pump(tester, _FakeNotesApi());
    await openTags(tester);
    expect(find.text('No tags yet.'), findsOneWidget);
  });

  testWidgets('picks show as chips that can be removed', (tester) async {
    await _pump(tester, _FakeNotesApi(tagged));
    await openTags(tester);
    expect(find.byType(InputChip), findsNothing);
    expect(find.text('Clear all'), findsNothing);

    await tapAndSettle(tester, box('dart'));
    await tapAndSettle(tester, find.text('Sort'));
    await tapAndSettle(tester, radio('Oldest to newest'));
    expect(chip('dart'), findsOneWidget);
    expect(chip('Oldest to newest'), findsOneWidget);

    await tapAndSettle(
      tester,
      find.descendant(of: chip('dart'), matching: find.byIcon(Icons.close)),
    );
    expect(chip('dart'), findsNothing);
    expect(chip('Oldest to newest'), findsOneWidget);
  });

  testWidgets('clear all resets both, once applied', (tester) async {
    await _pump(tester, _FakeNotesApi(tagged));
    await openTags(tester);
    await tapAndSettle(tester, box('dart'));
    await tapAndSettle(tester, find.text('Apply'));

    await openTags(tester);
    await tapAndSettle(tester, find.text('Clear all'));
    expect(find.byType(InputChip), findsNothing);
    expect(find.text('Django'), findsNothing);

    await tapAndSettle(tester, find.text('Apply'));
    expect(find.text('Django'), findsOneWidget);
  });

  testWidgets('tag load failure shows a retry and a red snackbar', (
    tester,
  ) async {
    final api = _FakeNotesApi(tagged)..failTags = 'Server down';
    await _pump(tester, api);
    await openTags(tester);

    expect(find.text('Could not load tags. Tap to retry'), findsOneWidget);
    // The snackbar has to be inside the sheet, or the sheet would cover it.
    final bar = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(SnackBar),
    );
    expect(
      tester.widget<SnackBar>(bar).backgroundColor,
      const Color(0xFFD32F2F),
    );

    await tester.tap(find.text('Sort'));
    await _settle(tester);
    expect(radio('Oldest to newest'), findsOneWidget);
    await tester.tap(find.widgetWithText(InkWell, 'Tags').last);
    await _settle(tester);

    api.failTags = null;
    await tester.tap(find.text('Could not load tags. Tap to retry'));
    await _settle(tester);
    expect(box('dart'), findsOneWidget);
  });

  testWidgets('home loads older notes on request', (tester) async {
    await _pump(
      tester,
      _FakeNotesApi([for (var i = 1; i <= 25; i++) Note(id: i, title: 'N$i')]),
    );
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
    await tester.pump(); // Draws the list at its new offset.
    await tester.tap(find.text('Load more'));
    await _settle(tester);
    await tester.scrollUntilVisible(find.text('N25'), 400, scrollable: list);

    expect(find.text('N25'), findsOneWidget);
    expect(find.text('Load more'), findsNothing);
  });

  testWidgets('home load failure shows a retry and a red snackbar', (
    tester,
  ) async {
    final api = _FakeNotesApi(const [Note(id: 1, title: 'Django')]);
    api.failList = 'Server down';
    await _pump(tester, api);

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

  testWidgets('only the cards scroll on home', (tester) async {
    await _pump(
      tester,
      _FakeNotesApi([for (var i = 1; i <= 20; i++) Note(id: i, title: 'N$i')]),
    );
    tester.view.physicalSize = const Size(900, 900);
    await tester.pump();
    final add = tester.getTopLeft(find.text('Create note'));
    final search = tester.getTopLeft(_field('Search notes'));

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await _settle(tester);

    expect(find.text('N1'), findsNothing);
    expect(tester.getTopLeft(find.text('Create note')), add);
    expect(tester.getTopLeft(_field('Search notes')), search);
  });

  testWidgets('home fits a small screen with the keyboard open', (
    tester,
  ) async {
    await _pump(tester, _FakeNotesApi(tagged));
    tester.view.physicalSize = const Size(360, 640);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await _settle(tester);

    expect(tester.takeException(), isNull);
    expect(_field('Search notes').hitTestable(), findsOneWidget);
    expect(find.text('Django').hitTestable(), findsOneWidget);
  });
}
