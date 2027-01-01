import 'dart:async';

import 'package:app_frontend/main.dart';
import 'package:app_frontend/providers/session_provider.dart';
import 'package:app_frontend/services/auth_api.dart';
import 'package:app_frontend/services/notes_api.dart';
import 'package:app_frontend/services/token_storage.dart';
import 'package:app_frontend/widgets/shimmer.dart';
import 'package:app_frontend/widgets/shimmer_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

class _MemoryStorage extends TokenStorage {
  AuthTokens? tokens = const AuthTokens('fresh', 'r1');

  @override
  Future<void> clear() async => tokens = null;
}

class _FakeAuthApi extends AuthApi {
  _FakeAuthApi() : super(http.Client());

  AuthUser user = const AuthUser('Asha', 'a@b.com', '9876543210');
  String? failWith;
  String? loggedOutToken;
  Completer<void>? logoutReply;

  @override
  Future<AuthUser> me(String token) async => user;

  @override
  Future<void> updateMe(
    String token, {
    required String name,
    required String email,
  }) async {
    if (failWith != null) throw ApiException(failWith!, 400);
    user = AuthUser(name, email, user.phone);
  }

  @override
  Future<void> logout(String refreshToken) async {
    loggedOutToken = refreshToken;
    await logoutReply?.future;
    if (failWith != null) throw ApiException(failWith!);
  }
}

class _NoNotesApi extends NotesApi {
  _NoNotesApi() : super(http.Client());

  List<TagCount> counts = const [
    (tag: (id: 1, name: 'django'), count: 5),
    (tag: (id: 2, name: 'vip1'), count: 1),
    (tag: (id: 3, name: 'premium'), count: 0),
  ];
  String? failTags;

  /// Holds back the tags until completed.
  Completer<void>? slowTags;

  /// Tag ids of the last list request.
  List<int> listedTags = const [];

  @override
  Future<List<TagCount>> tagCounts(String token) async {
    await slowTags?.future;
    if (failTags != null) throw ApiException(failTags!, 500);
    return counts;
  }

  @override
  Future<NotesPage> list(
    String token, {
    String search = '',
    List<int> tagIds = const [],
    NoteSort? sort,
    int page = 1,
  }) async {
    listedTags = tagIds;
    return (
      notes: <Note>[],
      hasMore: false,
      stats: (notes: 0, tags: 0, thisWeek: 0),
    );
  }
}

Future<void> _settle(WidgetTester tester) async {
  // pumpAndSettle never ends while a shimmer is on screen.
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}

Future<void> _openProfile(
  WidgetTester tester,
  _FakeAuthApi api,
  _MemoryStorage storage, [
  _NoNotesApi? notes,
]) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authApiProvider.overrideWithValue(api),
        notesApiProvider.overrideWithValue(notes ?? _NoNotesApi()),
        tokenStorageProvider.overrideWithValue(storage),
        initialTokensProvider.overrideWithValue(storage.tokens),
      ],
      child: const AuthApp(),
    ),
  );
  await _settle(tester);
  await tester.tap(find.text('Profile'));
  await _settle(tester);
}

/// The fields have hints, not labels, so find them by position.
Finder get _nameField => find.byType(TextFormField).at(0);
Finder get _emailField => find.byType(TextFormField).at(1);

Future<void> _openTags(WidgetTester tester, _NoNotesApi notes) async {
  await _openProfile(tester, _FakeAuthApi(), _MemoryStorage(), notes);
  await tester.tap(find.text('Tags'));
  await _settle(tester);
}

ListTile _row(WidgetTester tester, String text) =>
    tester.widget(find.widgetWithText(ListTile, text));

void main() {
  testWidgets('profile shows the account, tag count and version', (
    tester,
  ) async {
    // What the platform reports, built from pubspec.yaml.
    PackageInfo.setMockInitialValues(
      appName: 'Notes',
      packageName: 'app',
      version: '9.8.7',
      buildNumber: '1',
      buildSignature: '',
    );
    await _openProfile(tester, _FakeAuthApi(), _MemoryStorage());

    for (final text in ['A', 'Asha', 'a@b.com', '9876543210', 'v 9.8.7']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.widgetWithText(ListTile, '3'), findsOneWidget);
  });

  testWidgets('the tag list shows counts and opens Home filtered', (
    tester,
  ) async {
    final notes = _NoNotesApi();
    await _openTags(tester, notes);

    for (final text in ['5 notes', '1 note', '0 notes']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    // An unused tag has no notes to open.
    expect(_row(tester, 'premium').enabled, false);

    await tester.tap(find.text('django'));
    await _settle(tester);

    expect(notes.listedTags, [1]);
    expect(find.text('Your notes'), findsOneWidget);
  });

  testWidgets('the tag list shimmers while loading', (tester) async {
    final notes = _NoNotesApi()..slowTags = Completer<void>();
    await _openTags(tester, notes);

    expect(find.byType(ShimmerBox), findsWidgets);
    notes.slowTags!.complete();
    await _settle(tester);
    expect(find.text('django'), findsOneWidget);
  });

  testWidgets('a tag list failure shows retry and a red snackbar', (
    tester,
  ) async {
    final notes = _NoNotesApi()..failTags = 'Server down';
    await _openTags(tester, notes);

    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      const Color(0xFFD32F2F),
    );
    notes.failTags = null;
    await tester.tap(find.text('Could not load tags. Tap to retry'));
    await _settle(tester);
    expect(find.text('django'), findsOneWidget);
  });

  testWidgets('the tag list says when there are none', (tester) async {
    await _openTags(tester, _NoNotesApi()..counts = const []);

    expect(find.text('No tags yet.'), findsOneWidget);
  });
  testWidgets('edits name and email', (tester) async {
    final api = _FakeAuthApi();
    await _openProfile(tester, api, _MemoryStorage());

    await tester.tap(find.text('Edit profile'));
    await _settle(tester);
    for (final heading in ['Full name', 'Email']) {
      expect(find.text(heading), findsOneWidget, reason: heading);
    }
    await tester.enterText(_nameField, 'Asha K');
    await tester.enterText(_emailField, 'k@b.com');
    await tester.tap(find.text('Save'));
    await _settle(tester);

    expect(find.text('Asha K'), findsOneWidget);
    expect(find.text('k@b.com'), findsOneWidget);
  });

  testWidgets('invalid details are not sent', (tester) async {
    final api = _FakeAuthApi();
    await _openProfile(tester, api, _MemoryStorage());

    await tester.tap(find.text('Edit profile'));
    await _settle(tester);
    await tester.enterText(_nameField, ' ');
    await tester.enterText(_emailField, 'bad');
    await tester.tap(find.text('Save'));
    await _settle(tester);

    expect(find.text('Enter your name'), findsOneWidget);
    expect(api.user.name, 'Asha');
  });

  testWidgets('save failure shows a red snackbar and keeps the form', (
    tester,
  ) async {
    final api = _FakeAuthApi();
    await _openProfile(tester, api, _MemoryStorage());
    await tester.tap(find.text('Edit profile'));
    await _settle(tester);
    api.failWith = 'An account with this email already exists.';

    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      const Color(0xFFD32F2F),
    );
    expect(
      find.text('An account with this email already exists.'),
      findsOneWidget,
    );
    expect(find.text('Edit your details'), findsOneWidget);
  });

  testWidgets('logout revokes the token on the server, with shimmer', (
    tester,
  ) async {
    final api = _FakeAuthApi()..logoutReply = Completer<void>();
    final storage = _MemoryStorage();
    await _openProfile(tester, api, storage);

    await tester.tap(find.text('Log out'));
    await tester.pump();
    expect(
      find.ancestor(of: find.text('Log out'), matching: find.byType(Shimmer)),
      findsOneWidget,
    );
    expect(storage.tokens, isNotNull);

    api.logoutReply!.complete();
    await _settle(tester);

    expect(api.loggedOutToken, 'r1');
    expect(storage.tokens, isNull);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('logout still works offline and reports the failure', (
    tester,
  ) async {
    final api = _FakeAuthApi()..failWith = 'Unable to reach the server.';
    final storage = _MemoryStorage();
    await _openProfile(tester, api, storage);

    await tester.tap(find.text('Log out'));
    await _settle(tester);

    expect(storage.tokens, isNull);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(
      find.text('Logged out on this device only. Unable to reach the server.'),
      findsOneWidget,
    );
  });
}
