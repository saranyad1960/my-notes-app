import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/filter_draft_provider.dart';
import '../providers/notes_provider.dart';
import '../services/notes_api.dart';
import 'app_snackbar.dart';
import 'primary_button.dart';
import 'retry_button.dart';
import 'shimmer_box.dart';
import 'side_tab.dart';

/// Bottom sheet that picks the tags to filter notes by and their order.
/// Both take effect together on Apply.
class FilterSortSheet extends ConsumerWidget {
  const FilterSortSheet._();

  static const _tilePadding = EdgeInsets.symmetric(horizontal: 8);

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    // Its own messenger, so a snackbar isn't hidden behind the sheet.
    builder: (_) => const SizedBox(
      height: 488,
      child: ScaffoldMessenger(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            top: false,
            child: Padding(
              // The drag handle already spaces the top.
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: FilterSortSheet._(),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(tagsProvider, AppSnackbar.onLoadError(context));
    final draft = ref.watch(filterDraftProvider);
    final notifier = ref.read(filterDraftProvider.notifier);
    final textTheme = Theme.of(context).textTheme;
    final chips = [
      for (final tag in draft.tags) (tag.name, () => notifier.toggleTag(tag)),
      if (draft.sort case final sort?) (sort.label, notifier.clearSort),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8),
          // Keeps its height when Clear all is hidden.
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                Expanded(
                  child: Text('Filter & Sort', style: textTheme.titleLarge),
                ),
                if (chips.isNotEmpty)
                  TextButton(
                    onPressed: notifier.clear,
                    child: Text('Clear all', style: textTheme.labelSmall),
                  ),
              ],
            ),
          ),
        ),
        if (chips.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              spacing: 8,
              children: [
                for (final (label, onRemove) in chips)
                  InputChip(
                    label: Text(label),
                    deleteIcon: const Icon(Icons.close, size: 16),
                    deleteButtonTooltipMessage: 'Remove $label',
                    onDeleted: onRemove,
                  ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        const Divider(height: 1),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 112,
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    for (final (tab, label) in const [
                      (FilterTab.tags, 'Tags'),
                      (FilterTab.sort, 'Sort'),
                    ])
                      SideTab(
                        label: label,
                        selected: draft.tab == tab,
                        onTap: () => notifier.openTab(tab),
                      ),
                  ],
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: switch (draft.tab) {
                  FilterTab.tags => _tags(ref, draft.tags),
                  FilterTab.sort => _sortOptions(ref, draft.sort),
                },
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ),
              Expanded(
                child: PrimaryButton(
                  text: 'Apply',
                  onPressed: () {
                    notifier.apply();
                    Navigator.pop(context);
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tags(WidgetRef ref, Set<NoteTag> selected) => ref
      .watch(tagsProvider)
      .when(
        skipLoadingOnRefresh: false,
        loading: () => const SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: Column(
            spacing: 12,
            children: [
              ShimmerBox(width: double.infinity, height: 40),
              ShimmerBox(width: double.infinity, height: 40),
              ShimmerBox(width: double.infinity, height: 40),
            ],
          ),
        ),
        error: (_, _) => Center(
          child: RetryButton(
            label: 'Could not load tags. Tap to retry',
            onPressed: () => ref.invalidate(tagsProvider),
          ),
        ),
        data: (tags) {
          // Keep selected tags even if their last note was removed.
          final options = {...tags, ...selected};
          if (options.isEmpty) return const Center(child: Text('No tags yet.'));
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              for (final tag in options)
                CheckboxListTile(
                  contentPadding: _tilePadding,
                  value: selected.contains(tag),
                  onChanged: (_) =>
                      ref.read(filterDraftProvider.notifier).toggleTag(tag),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(tag.name),
                ),
            ],
          );
        },
      );

  Widget _sortOptions(WidgetRef ref, NoteSort? selected) =>
      RadioGroup<NoteSort>(
        groupValue: selected,
        onChanged: (sort) {
          if (sort != null) {
            ref.read(filterDraftProvider.notifier).selectSort(sort);
          }
        },
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            for (final sort in NoteSort.values)
              RadioListTile<NoteSort>(
                value: sort,
                contentPadding: _tilePadding,
                title: Text(sort.label),
              ),
          ],
        ),
      );
}
