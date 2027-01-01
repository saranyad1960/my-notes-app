import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/main_tab_provider.dart';
import '../widgets/auth_background.dart';
import 'home_screen.dart';
import 'profile_screen.dart';

/// Post-login shell with the bottom navigation bar. Home is the first tab.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  static const _tabs = <Widget>[HomeScreen(), ProfileScreen()];

  /// Tabs are built on first visit, so unopened ones make no requests.
  final _visited = <int>{};

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(mainTabProvider);
    _visited.add(index);
    return Scaffold(
      body: AuthBackground(
        child: IndexedStack(
          index: index,
          children: [
            for (var i = 0; i < _tabs.length; i++)
              _visited.contains(i) ? _tabs[i] : const SizedBox.shrink(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: ref.read(mainTabProvider.notifier).show,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
