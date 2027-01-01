import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The bottom bar tab on screen. A provider so other screens can switch it.
class MainTabNotifier extends Notifier<int> {
  static const home = 0;

  @override
  int build() => home;

  void show(int tab) => state = tab;
}

final mainTabProvider = NotifierProvider.autoDispose<MainTabNotifier, int>(
  MainTabNotifier.new,
);
