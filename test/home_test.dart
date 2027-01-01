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

class _FakeAuthApi extends AuthApi {
  _FakeAuthApi() : super(http.Client());

  @override
  Future<AuthUser> me(String token) async =>
      const AuthUser('Asha', 'a@b.com', '9876543210');
}

class _FakeNotesApi extends NotesApi {
  _FakeNotesApi(this.notes) : super(http.Client());

  final List<Note> notes;
  bool failList = false;

  /// Holds back a search until completed.
  Completer<void>? slowSearch;

  @override
  Future<NotesPage> list(
    String token, {
    String search = '',
    List<int> tagIds = const [],
    NoteSort? sort,
    int page = 1,
  }) async {
    if (search.isNotEmpty) await slowSearch?.future;
    if (failList) throw const ApiException('Server down', 500);
    return (
      notes: notes,
      hasMore: false,
      stats: (notes: 12, tags: 4, thisWeek: 3),
    );
  }
}

Future<void> _settle(WidgetTester tester) async {
  // pumpAndSettle never ends while a shimmer is on screen.
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}

Future<void> _pump(WidgetTester tester, _FakeNotesApi notes) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authApiProvider.overrideWithValue(_FakeAuthApi()),
        notesApiProvider.overrideWithValue(notes),
        initialTokensProvider.overrideWithValue(const AuthTokens('a', 'r')),
      ],
      child: const AuthApp(),
    ),
  );
  await _settle(tester);
}

void main() {
  testWidgets('home shows totals', (tester) async {
    await _pump(tester, _FakeNotesApi([]));

    for (final text in ['12', 'Notes', '4', 'Tags', '3', 'Last 7 days']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('totals come back when a failed list is retried', (tester) async {
    final api = _FakeNotesApi([])..failList = true;
    await _pump(tester, api);

    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Last 7 days'), findsNothing);

    api.failList = false;
    await tester.tap(find.text('Could not load notes. Tap to retry'));
    await _settle(tester);
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('totals stay while a search loads', (tester) async {
    final api = _FakeNotesApi([])..slowSearch = Completer<void>();
    await _pump(tester, api);

    await tester.enterText(find.byType(TextFormField), 'django');
    await _settle(tester);
    expect(find.text('12'), findsOneWidget);

    api.slowSearch!.complete();
    await _settle(tester);
    expect(find.text('12'), findsOneWidget);
  });
}
