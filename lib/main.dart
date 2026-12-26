import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/session_provider.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'services/token_storage.dart';
import 'theme/app_colors.dart';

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
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.violet,
          brightness: Brightness.dark,
        ),
      ),
      home: _root(ref.read(sessionProvider) != null),
    );
  }
}
