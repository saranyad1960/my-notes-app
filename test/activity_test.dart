import 'package:app_frontend/main.dart';
import 'package:app_frontend/providers/session_provider.dart';
import 'package:app_frontend/services/auth_api.dart';
import 'package:app_frontend/services/notes_api.dart';
import 'package:app_frontend/services/token_storage.dart';
import 'package:app_frontend/utils/dates.dart';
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
  bool failStats = false;

  @override
  Future<NotesPage> list(
    String token, {
    String search = '',
    String tag = '',
    int page = 1,
  }) async => (notes: notes, hasMore: false);

  @override
  Future<NoteStats> stats(String token) async {
    if (failStats) throw const ApiException('Server down', 500);
    return (notes: 12, tags: 4, thisWeek: 3);
  }
}

Future<void> _settle(WidgetTester tester) async {
  // pumpAndSettle never ends: the background animation repeats forever.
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
  test('day labels', () {
    final now = DateTime(2026, 3, 1, 9);
    expect(dayLabel(DateTime(2026, 3, 1, 0, 5), now), 'Today');
    expect(dayLabel(DateTime(2026, 2, 28, 23, 59), now), 'Yesterday');
    expect(dayLabel(DateTime(2025, 12, 31), now), '31 Dec 2025');
    expect(timeLabel(DateTime(2026, 1, 1, 7, 5)), '07:05');
  });

  testWidgets('home shows totals', (tester) async {
    await _pump(tester, _FakeNotesApi([]));

    for (final text in ['12', 'Notes', '4', 'Tags', '3', 'Last 7 days']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('stats failure shows retry and a red snackbar', (tester) async {
    final api = _FakeNotesApi([])..failStats = true;
    await _pump(tester, api);

    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      const Color(0xFFD32F2F),
    );
    api.failStats = false;
    await tester.tap(find.text('Could not load totals. Tap to retry'));
    await _settle(tester);
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('activity groups added and edited notes by day', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 10, 30);
    final yesterday = DateTime(now.year, now.month, now.day - 1, 8);
    await _pump(
      tester,
      _FakeNotesApi([
        Note(
          id: 1,
          title: 'Edited one',
          createdAt: yesterday,
          updatedAt: today,
        ),
        Note(
          id: 2,
          title: 'Added one',
          createdAt: yesterday,
          updatedAt: yesterday,
        ),
      ]),
    );

    await tester.tap(find.text('Activity'));
    await _settle(tester);

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.textContaining('Edited · 10:30'), findsOneWidget);
    expect(find.textContaining('Added · 08:00'), findsOneWidget);
  });
}
