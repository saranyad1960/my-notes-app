import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_frontend/main.dart';
import 'package:app_frontend/services/auth_api.dart';
import 'package:app_frontend/services/token_storage.dart';
import 'package:app_frontend/widgets/top_message.dart';
import 'package:http/http.dart' as http;
import 'package:phone_form_field/phone_form_field.dart';

/// Fake backend: OTP "000000" is rejected, everything else succeeds.
class _FakeAuthApi extends AuthApi {
  _FakeAuthApi() : super(http.Client());

  /// The phone number of the last login or signup.
  String? sentPhone;

  @override
  Future<OtpSent> signup({
    required String name,
    required String email,
    required String phone,
  }) async {
    sentPhone = phone;
    return OtpSent(phone, 'OTP sent to $phone', null);
  }

  @override
  Future<OtpSent> login(String phone) async {
    sentPhone = phone;
    return OtpSent(phone, 'OTP sent to $phone', null);
  }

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
  // pumpAndSettle never ends while a shimmer is on screen.
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _pumpApp(WidgetTester tester, [_FakeAuthApi? api]) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authApiProvider.overrideWithValue(api ?? _FakeAuthApi()),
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

Future<void> _toggleCountries(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('country-code-chip')));
  await _settle(tester);
}

Finder get _countrySearch =>
    find.widgetWithText(TextFormField, 'Search country');

/// Opens the dropdown, searches for [name] and taps it.
Future<void> _pickCountry(WidgetTester tester, String name) async {
  await _toggleCountries(tester);
  await tester.enterText(_countrySearch, name);
  await _settle(tester);
  await tester.tap(find.widgetWithText(ListTile, name));
  await _settle(tester);
}

void main() {
  testWidgets('login sends the number with India\'s code by default', (
    tester,
  ) async {
    final api = _FakeAuthApi();
    await _pumpApp(tester, api);

    expect(find.textContaining('+ 91'), findsOneWidget);
    await _loginToOtp(tester);

    expect(api.sentPhone, '+919876543210');
  });

  testWidgets('no domestic 0 is added beside the country code', (tester) async {
    await _pumpApp(tester);

    await tester.enterText(find.byType(EditableText), '9876543210');
    await tester.pump();

    final shown = tester.widget<EditableText>(find.byType(EditableText));
    expect(shown.controller.text, isNot(startsWith('0')));
    expect(shown.controller.text.replaceAll(' ', ''), '9876543210');
  });

  testWidgets('a missing or wrong number is not sent', (tester) async {
    final api = _FakeAuthApi();
    await _pumpApp(tester, api);

    await tester.tap(find.text('Send OTP'));
    await _settle(tester);
    expect(find.text('Enter your phone number'), findsOneWidget);

    await tester.enterText(find.byType(EditableText), '12345');
    await tester.tap(find.text('Send OTP'));
    await _settle(tester);
    expect(find.text('Enter a valid India mobile number'), findsOneWidget);
    expect(api.sentPhone, isNull);
  });

  testWidgets('signup sends the picked country\'s code', (tester) async {
    final api = _FakeAuthApi();
    await _pumpApp(tester, api);
    await tester.tap(find.text('Sign up'));
    await _settle(tester);
    await _pickCountry(tester, 'Singapore');

    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), 'Asha');
    await tester.enterText(fields.at(1), 'a@b.com');
    await tester.enterText(fields.at(2), '81234567');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign up'));
    await _settle(tester);

    expect(api.sentPhone, '+6581234567');
  });

  testWidgets('the error names the country and updates when it changes', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _pickCountry(tester, 'Canada');
    // A US area code.
    await tester.enterText(find.byType(EditableText), '8598589589');
    await tester.tap(find.text('Send OTP'));
    await _settle(tester);
    expect(find.text('Enter a valid Canada mobile number'), findsOneWidget);

    await _pickCountry(tester, 'United States');

    expect(find.textContaining('mobile number'), findsNothing);
  });

  testWidgets('countries drop down under the field, as wide as it', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _toggleCountries(tester);
    // Measured once open, as the screen scrolls to show the list.
    final field = tester.getRect(find.byType(PhoneFormField));

    final search = tester.getRect(_countrySearch);
    expect(search.top, greaterThan(field.bottom));
    expect(search.width, closeTo(field.width, 20));
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    // India leads the list.
    expect(
      tester.getTopLeft(find.widgetWithText(ListTile, 'India')).dy,
      lessThan(tester.getTopLeft(find.widgetWithText(ListTile, 'Albania')).dy),
    );

    await _toggleCountries(tester);
    expect(_countrySearch, findsNothing);
  });

  testWidgets('countries can be searched by dial code', (tester) async {
    await _pumpApp(tester);
    await _toggleCountries(tester);

    await tester.enterText(_countrySearch, '+65');
    await _settle(tester);

    expect(find.widgetWithText(ListTile, 'Singapore'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'India'), findsNothing);
  });

  testWidgets('otp message stays on screen when the keyboard opens', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _loginToOtp(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 800);
    await tester.pump();

    final message = tester.getRect(find.text('OTP sent to +919876543210'));
    expect(message.top, greaterThanOrEqualTo(0));
    expect(message.bottom, lessThan(200));
  });

  testWidgets('login <-> signup navigation', (tester) async {
    await _pumpApp(tester);
    expect(find.text('Welcome back'), findsOneWidget);

    await tester.tap(find.text('Sign up'));
    await _settle(tester);
    expect(find.text('Create account'), findsOneWidget);

    await tester.tap(find.text('Log in'));
    await _settle(tester);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('login -> otp -> verified', (tester) async {
    await _pumpApp(tester);
    await _loginToOtp(tester);
    expect(find.text('Verify OTP'), findsOneWidget);
    expect(find.text('OTP sent to +919876543210'), findsOneWidget);
    final sent = tester.widget<TopMessage>(find.byType(TopMessage));
    expect(sent.color, const Color(0xFF2E7D32));

    await _enterOtp(tester, '123456');
    await tester.tap(find.text('Verify'));
    await _settle(tester);
    expect(find.text('Verify OTP'), findsNothing);
    expect(find.byType(TopMessage), findsNothing);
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
