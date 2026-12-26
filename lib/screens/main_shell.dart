import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../widgets/auth_background.dart';
import 'activity_screen.dart';
import 'explore_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';

/// Post-login shell with the bottom navigation bar. Home is the first tab.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const _tabs = <Widget>[
    HomeScreen(),
    ExploreScreen(),
    ActivityScreen(),
    ProfileScreen(),
  ];

  int _index = 0;

  /// Tabs are built on first visit, so unopened ones make no requests.
  final _visited = {0};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Lets the background run behind the translucent navigation bar.
      extendBody: true,
      body: AuthBackground(
        child: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < _tabs.length; i++)
              _visited.contains(i) ? _tabs[i] : const SizedBox.shrink(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() {
          _index = i;
          _visited.add(i);
        }),
        backgroundColor: AppColors.navy.withValues(alpha: 0.55),
        // The gradient pill in [_destination] replaces the flat indicator.
        indicatorColor: Colors.transparent,
        destinations: [
          _destination(Icons.home_outlined, Icons.home, 'Home'),
          _destination(Icons.explore_outlined, Icons.explore, 'Explore'),
          _destination(
            Icons.notifications_none,
            Icons.notifications,
            'Activity',
          ),
          _destination(Icons.person_outline, Icons.person, 'Profile'),
        ],
      ),
    );
  }

  Widget _destination(IconData icon, IconData selectedIcon, String label) =>
      NavigationDestination(
        icon: Icon(icon),
        selectedIcon: Container(
          width: 64,
          height: 32,
          decoration: const ShapeDecoration(
            shape: StadiumBorder(),
            gradient: AppColors.primaryGradient,
          ),
          child: Icon(selectedIcon, color: Colors.white),
        ),
        label: label,
      );
}
