import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/tag_search_provider.dart';
import '../services/notes_api.dart';
import 'app_snackbar.dart';
import 'auth_text_field.dart';
import 'retry_button.dart';
import 'shimmer.dart';
import 'shimmer_box.dart';

/// The open part of the tag dropdown: a search box, the matching tags, and a
/// row to create the searched tag when the user doesn't have it yet.
class TagPicker extends ConsumerStatefulWidget {
  /// Shown while nothing is searched.
  final List<NoteTag> options;
  final Set<NoteTag> selected;
  final bool creating;
  final ValueChanged<NoteTag> onToggle;

  /// Returns whether the tag was created.
  final Future<bool> Function(String name) onCreate;

  const TagPicker({
    super.key,
    required this.options,
    required this.selected,
    required this.creating,
    required this.onToggle,
    required this.onCreate,
  });

  @override
  ConsumerState<TagPicker> createState() => _TagPickerState();
}

class _TagPickerState extends ConsumerState<TagPicker> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _create(String name) async {
    final created = await widget.onCreate(name);
    if (!created || !mounted) return;
    _search.clear();
    ref.read(tagSearchProvider.notifier).clear();
  }

  /// The name as the backend would store it, to compare with existing tags.
  static String _normalize(String name) =>
      name.replaceFirst(RegExp('^#+'), '').trim().toLowerCase();

  @override
  Widget build(BuildContext context) {
    final search = ref.watch(tagSearchProvider);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: AuthTextField(
            label: 'Search tags',
            icon: Icons.search,
            isSearch: true,
            controller: _search,
            // Room for the results above the keyboard.
            bottomSpace: 200,
            onChanged: ref.read(tagSearchProvider.notifier).type,
          ),
        ),
        if (search.isEmpty) _list(widget.options) else _results(search),
      ],
    );
  }

  Widget _results(String search) {
    ref.listen(tagResultsProvider, AppSnackbar.onLoadError(context));

    return ref
        .watch(tagResultsProvider)
        .when(
          skipLoadingOnRefresh: false,
          skipLoadingOnReload: false,
          loading: () => const Padding(
            padding: EdgeInsets.all(12),
            child: ShimmerBox(width: double.infinity, height: 40),
          ),
          error: (_, _) => RetryButton(
            label: 'Could not search tags. Tap to retry',
            onPressed: () => ref.invalidate(tagResultsProvider),
          ),
          data: (tags) {
            final name = _normalize(search);
            final exists = tags.any((tag) => tag.name == name);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _list(tags),
                if (name.isNotEmpty && !exists) _createRow(name),
              ],
            );
          },
        );
  }

  Widget _list(List<NoteTag> tags) => ConstrainedBox(
    // Scrolls when there are many tags.
    constraints: const BoxConstraints(maxHeight: 240),
    child: ListView(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      children: [
        for (final tag in tags)
          CheckboxListTile(
            value: widget.selected.contains(tag),
            onChanged: (_) => widget.onToggle(tag),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(tag.name),
          ),
      ],
    ),
  );

  Widget _createRow(String name) {
    final row = ListTile(
      leading: const Icon(Icons.add),
      title: Text('create "$name"'),
      onTap: widget.creating ? null : () => _create(name),
    );
    return widget.creating ? Shimmer(child: row) : row;
  }
}
