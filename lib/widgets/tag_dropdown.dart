import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/tag_dropdown_provider.dart';
import '../providers/tag_search_provider.dart';
import '../services/notes_api.dart';
import 'app_snackbar.dart';
import 'tag_picker.dart';

/// Field that drops down a list of tags to pick any number of them.
/// It names the picked tag, or counts them when there are several. The list
/// always opens below the field, pushing down what follows, and can be searched
/// or added to.
class TagDropdown extends ConsumerWidget {
  final List<NoteTag> options;
  final Set<NoteTag> selected;
  final ValueChanged<NoteTag> onToggle;
  const TagDropdown({
    super.key,
    required this.options,
    required this.selected,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(tagDropdownOpenProvider);
    final menu = ref.read(tagDropdownOpenProvider.notifier);
    final colors = Theme.of(context).colorScheme;
    // Watched here so a create finishes even if the list is closed meanwhile.
    final creating = ref.watch(tagCreateProvider);

    void toggle() {
      FocusScope.of(context).unfocus();
      menu.toggle();
      // Scrolls the newly opened list into view.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 200),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      });
    }

    return TapRegion(
      onTapOutside: (_) => menu.close(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          InkWell(
            onTap: toggle,
            child: InputDecorator(
              isEmpty: selected.isEmpty,
              decoration: InputDecoration(
                hintText: 'Select tags',
                suffixIcon: Icon(
                  open ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                ),
              ),
              child: selected.isEmpty
                  ? null
                  : Text(
                      selected.length == 1
                          ? selected.first.name
                          : 'Selected tags (${selected.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
            ),
          ),
          if (open)
            Material(
              color: colors.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
                side: BorderSide(color: colors.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: TagPicker(
                options: options,
                selected: selected,
                creating: creating,
                onToggle: onToggle,
                onCreate: (name) async {
                  final error = await ref
                      .read(tagCreateProvider.notifier)
                      .create(
                        name,
                        onCreated: (tag) {
                          if (!selected.contains(tag)) onToggle(tag);
                        },
                      );
                  if (error != null && context.mounted) {
                    AppSnackbar.error(context, error);
                  }
                  return error == null;
                },
              ),
            ),
        ],
      ),
    );
  }
}
