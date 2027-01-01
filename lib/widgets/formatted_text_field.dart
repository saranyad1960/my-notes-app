import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/content_editor_provider.dart';
import '../services/notes_api.dart';
import '../utils/quill_formatting.dart';
import 'format_toolbar.dart';

/// A tall text box with a formatting toolbar.
class FormattedTextField extends ConsumerWidget {
  final Note? note;
  final String hint;
  const FormattedTextField({super.key, required this.note, required this.hint});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editor = ref.watch(contentEditorProvider(note));
    final controller = editor.controller;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    // Tapping a button must not close the keyboard.
    return TextFieldTapRegion(
      child: Material(
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            // Only the toolbar rebuilds when the active formats change.
            Consumer(
              builder: (context, ref, _) => FormatToolbar(
                active: ref.watch(activeFormattingProvider(note)),
                onFormat: (format) => toggleFormat(controller, format),
                onList: (list) => toggleList(controller, list),
              ),
            ),
            const Divider(height: 1),
            QuillEditor(
              controller: controller,
              focusNode: editor.focusNode,
              scrollController: editor.scrollController,
              config: QuillEditorConfig(
                placeholder: hint,
                minHeight: 240,
                padding: const EdgeInsets.all(16),
                textCapitalization: TextCapitalization.sentences,
                // The package's own placeholder color ignores the theme.
                customStyles: DefaultStyles(
                  placeHolder: DefaultTextBlockStyle(
                    theme.textTheme.bodyLarge!.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                    HorizontalSpacing.zero,
                    VerticalSpacing.zero,
                    VerticalSpacing.zero,
                    null,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
