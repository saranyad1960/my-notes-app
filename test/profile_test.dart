import 'dart:async';

import 'package:app_frontend/main.dart';
import 'package:app_frontend/providers/session_provider.dart';
import 'package:app_frontend/services/auth_api.dart';
import 'package:app_frontend/services/notes_api.dart';
import 'package:app_frontend/services/token_storage.dart';
import 'package:app_frontend/widgets/shimmer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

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

  @override
  Future<NoteStats> stats(String token) async =>
      (notes: 0, tags: 0, thisWeek: 0);

  @override
  Future<NotesPage> list(
    String token, {
    String search = '',
    String tag = '',
    int page = 1,
  }) async => (notes: <Note>[], hasMore: false);
}

Future<void> _settle(WidgetTester tester) async {
  // pumpAndSettle never ends: the background animation repeats forever.
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}

Future<void> _openProfile(
  WidgetTester tester,
  _FakeAuthApi api,
  _MemoryStorage storage,
) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authApiProvider.overrideWithValue(api),
        notesApiProvider.overrideWithValue(_NoNotesApi()),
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

void main() {
  testWidgets('edits name and email', (tester) async {
    final api = _FakeAuthApi();
    await _openProfile(tester, api, _MemoryStorage());

    await tester.tap(find.text('Edit profile'));
    await _settle(tester);
    for (final heading in ['Full Name', 'Email']) {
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

    await tester.tap(find.text('Logout'));
    await tester.pump();
    expect(
      find.ancestor(of: find.text('Logout'), matching: find.byType(Shimmer)),
      findsOneWidget,
    );
    expect(storage.tokens, isNotNull);

    api.logoutReply!.complete();
    await _settle(tester);

    expect(api.loggedOutToken, 'r1');
    expect(storage.tokens, isNull);
    expect(find.text('Welcome Back'), findsOneWidget);
  });

  testWidgets('logout still works offline and reports the failure', (
    tester,
  ) async {
    final api = _FakeAuthApi()..failWith = 'Unable to reach the server.';
    final storage = _MemoryStorage();
    await _openProfile(tester, api, storage);

    await tester.tap(find.text('Logout'));
    await _settle(tester);

    expect(storage.tokens, isNull);
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(
      find.text('Logged out on this device only. Unable to reach the server.'),
      findsOneWidget,
    );
  });
}
