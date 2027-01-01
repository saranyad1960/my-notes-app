import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phone_form_field/phone_form_field.dart';
import 'providers/session_provider.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'services/token_storage.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final tokens = await TokenStorage().read();
  runApp(
    ProviderScope(
      overrides: [initialTokensProvider.overrideWithValue(tokens)],
      child: const AuthApp(),
    ),
  );
}

class AuthApp extends ConsumerStatefulWidget {
  const AuthApp({super.key});

  @override
  ConsumerState<AuthApp> createState() => _AuthAppState();
}

class _AuthAppState extends ConsumerState<AuthApp> {
  final _navigator = GlobalKey<NavigatorState>();

  Widget _root(bool loggedIn) =>
      loggedIn ? const MainShell() : const LoginScreen();

  @override
  Widget build(BuildContext context) {
    // The only place that moves between the logged-in and logged-out screens.
    ref.listen<bool>(
      sessionProvider.select((tokens) => tokens != null),
      (_, loggedIn) => _navigator.currentState!.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => _root(loggedIn)),
        (_) => false,
      ),
    );
    return MaterialApp(
      title: 'My Notes',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigator,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      // The note editor's menus and tooltips need these.
      localizationsDelegates: [
        ...FlutterQuillLocalizations.localizationsDelegates,
        // The phone field and its country names.
        ...PhoneFieldLocalization.delegates,
      ],
      supportedLocales: FlutterQuillLocalizations.supportedLocales,
      home: _root(ref.read(sessionProvider) != null),
    );
  }
}
