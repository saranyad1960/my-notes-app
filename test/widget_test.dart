import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_frontend/main.dart';
import 'package:app_frontend/services/auth_api.dart';
import 'package:app_frontend/services/token_storage.dart';
import 'package:http/http.dart' as http;

/// Fake backend: OTP "000000" is rejected, everything else succeeds.
class _FakeAuthApi extends AuthApi {
  _FakeAuthApi() : super(http.Client());

  @override
  Future<OtpSent> login(String phone) async =>
      OtpSent(phone, 'OTP sent to $phone', null);

  @override
  Future<AuthTokens> verifyOtp(String destination, String code) async {
    if (code == '000000') {
      throw const ApiException('Invalid OTP. Please try again.');
    }
    return const AuthTokens('access', 'refresh');
  }

  @override
  Future<AuthUser> me(String token) async =>
      const AuthUser('Asha', 'a@b.com', '9876543210');
}

/// Keeps tests off the platform's secure storage.
class _FakeTokenStorage extends TokenStorage {
  @override
  Future<void> save(AuthTokens tokens) async {}
}

Future<void> _settle(WidgetTester tester) async {
  // pumpAndSettle never ends: the background animation repeats forever.
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authApiProvider.overrideWithValue(_FakeAuthApi()),
        tokenStorageProvider.overrideWithValue(_FakeTokenStorage()),
      ],
      child: const AuthApp(),
    ),
  );
}

Future<void> _loginToOtp(WidgetTester tester) async {
  await tester.enterText(find.byType(EditableText).at(0), '9876543210');
  await tester.tap(find.text('Send OTP'));
  await _settle(tester);
}

Future<void> _enterOtp(WidgetTester tester, String code) async {
  for (var i = 0; i < 6; i++) {
    await tester.enterText(find.byType(EditableText).at(i), code[i]);
  }
  await tester.pump();
}

String _otpText(WidgetTester tester) => tester
    .widgetList<EditableText>(find.byType(EditableText))
    .map((box) => box.controller.text.isEmpty ? '_' : box.controller.text)
    .join();

void main() {
  testWidgets('login <-> signup navigation', (tester) async {
    await _pumpApp(tester);
    expect(find.text('Welcome Back'), findsOneWidget);

    await tester.tap(find.text('Sign Up'));
    await _settle(tester);
    expect(find.text('Create Account'), findsOneWidget);

    await tester.tap(find.text('Login'));
    await _settle(tester);
    expect(find.text('Welcome Back'), findsOneWidget);
  });

  testWidgets('login -> otp -> verified', (tester) async {
    await _pumpApp(tester);
    await _loginToOtp(tester);
    expect(find.text('Verify OTP'), findsOneWidget);
    expect(find.text('OTP sent to 9876543210'), findsOneWidget);
    final sent = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(sent.backgroundColor, const Color(0xFF2E7D32));

    await _enterOtp(tester, '123456');
    await tester.tap(find.text('Verify'));
    await _settle(tester);
    expect(find.text('Verify OTP'), findsNothing);
  });

  testWidgets('wrong otp shows error and stays on otp screen', (tester) async {
    await _pumpApp(tester);
    await _loginToOtp(tester);

    await _enterOtp(tester, '000000');
    await tester.tap(find.text('Verify'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Invalid OTP. Please try again.'), findsOneWidget);
    final err = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(err.backgroundColor, const Color(0xFFD32F2F));
    expect(find.text('Verify OTP'), findsOneWidget);
  });

  testWidgets('typing in a filled otp box replaces only that digit', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _loginToOtp(tester);
    await _enterOtp(tester, '123456');

    // Cursor after the old digit, then before it.
    await tester.enterText(find.byType(EditableText).at(5), '67');
    expect(_otpText(tester), '123457');

    await tester.showKeyboard(find.byType(EditableText).at(1));
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '2',
        selection: TextSelection.collapsed(offset: 0),
      ),
    );
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '82',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    await tester.pump();
    expect(_otpText(tester), '183457');
  });

  testWidgets('retyping the same otp digit moves to the next box', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _loginToOtp(tester);
    await _enterOtp(tester, '123456');

    await tester.enterText(find.byType(EditableText).at(0), '11');
    await tester.pump();

    final next = tester.widget<EditableText>(find.byType(EditableText).at(1));
    expect(next.focusNode.hasFocus, isTrue);
  });

  testWidgets('pasting a code over a filled otp box fills all boxes', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _loginToOtp(tester);
    await _enterOtp(tester, '123456');

    await tester.enterText(find.byType(EditableText).at(5), '6654321');
    expect(_otpText(tester), '654321');
  });

  testWidgets('backspace in an empty otp box clears the previous one', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _loginToOtp(tester);
    await tester.enterText(find.byType(EditableText).at(0), '1');
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(_otpText(tester), '______');
  });

  testWidgets('otp countdown does not create new focus nodes', (tester) async {
    await _pumpApp(tester);
    await _loginToOtp(tester);
    final before = FocusManager.instance.rootScope.descendants.toSet();

    await tester.pump(const Duration(seconds: 1));

    final after = FocusManager.instance.rootScope.descendants.toSet();
    expect(after.difference(before), isEmpty);
  });
}
