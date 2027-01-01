import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the tag dropdown is showing its options.
class TagDropdownNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;

  void close() => state = false;
}

final tagDropdownOpenProvider =
    NotifierProvider.autoDispose<TagDropdownNotifier, bool>(
      TagDropdownNotifier.new,
    );
