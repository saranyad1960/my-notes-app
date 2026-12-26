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
  _MemoryStorage(this.tokens);

  AuthTokens? tokens;

  @override
  Future<AuthTokens?> read() async => tokens;

  @override
  Future<void> save(AuthTokens value) async => tokens = value;

  @override
  Future<void> clear() async => tokens = null;
}

/// Accepts only the access token "fresh"; [onRefresh] decides how renewal goes.
class _FakeApi extends AuthApi {
  _FakeApi({this.onRefresh}) : super(http.Client());

  final Future<AuthTokens> Function()? onRefresh;

  @override
  Future<AuthUser> me(String token) async {
    if (token != 'fresh') throw const ApiException('Token expired', 401);
    return const AuthUser('Asha', 'a@b.com', '9876543210');
  }

  @override
  Future<AuthTokens> refresh(String refreshToken) => onRefresh!();

  @override
  Future<void> logout(String refreshToken) async {}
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

Future<void> _pump(
  WidgetTester tester,
  _MemoryStorage storage,
  _FakeApi api,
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
  // pumpAndSettle never ends: the background animation repeats forever.
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}

void main() {
  testWidgets('saved token opens home with the profile', (tester) async {
    final storage = _MemoryStorage(const AuthTokens('fresh', 'r1'));
    await _pump(tester, storage, _FakeApi());

    expect(find.text('Hi Asha 👋'), findsOneWidget);
    expect(find.text('Welcome Back'), findsNothing);
  });

  testWidgets('no token opens login', (tester) async {
    await _pump(tester, _MemoryStorage(null), _FakeApi());

    expect(find.text('Welcome Back'), findsOneWidget);
  });

  testWidgets('expired access token is renewed and saved', (tester) async {
    final storage = _MemoryStorage(const AuthTokens('old', 'r1'));
    final api = _FakeApi(
      onRefresh: () async => const AuthTokens('fresh', 'r2'),
    );
    await _pump(tester, storage, api);

    expect(find.text('Hi Asha 👋'), findsOneWidget);
    expect(storage.tokens?.refresh, 'r2');
  });

  testWidgets('rejected refresh token is deleted, goes to login', (
    tester,
  ) async {
    final storage = _MemoryStorage(const AuthTokens('old', 'r1'));
    final api = _FakeApi(
      onRefresh: () async => throw const ApiException('Blacklisted', 401),
    );
    await _pump(tester, storage, api);

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(storage.tokens, isNull);
    expect(find.text('Session expired. Please log in again.'), findsOneWidget);
  });

  testWidgets('network failure keeps the token and stays on home', (
    tester,
  ) async {
    final storage = _MemoryStorage(const AuthTokens('old', 'r1'));
    final api = _FakeApi(
      onRefresh: () async => throw const ApiException('Unable to reach'),
    );
    await _pump(tester, storage, api);

    expect(find.text('Could not load profile. Tap to retry'), findsOneWidget);
    expect(storage.tokens?.refresh, 'r1');
  });

  testWidgets('logout deletes the token and goes to login', (tester) async {
    final storage = _MemoryStorage(const AuthTokens('fresh', 'r1'));
    await _pump(tester, storage, _FakeApi());

    await tester.tap(find.text('Profile'));
    await tester.pump();
    await tester.tap(find.text('Logout'));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 1));
    }

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(storage.tokens, isNull);
  });
}
