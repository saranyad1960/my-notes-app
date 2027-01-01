import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/notes_api.dart';
import '../utils/quill_formatting.dart';
import '../utils/quill_markdown.dart';

/// What the note screen's content editor needs, kept for as long as the screen.
typedef ContentEditor = ({
  QuillController controller,
  FocusNode focusNode,
  ScrollController scrollController,
});

/// Null is a new note.
final contentEditorProvider = Provider.autoDispose.family<ContentEditor, Note?>(
  (ref, note) {
    final editor = (
      controller: QuillController(
        document: documentFromMarkdown(note?.content ?? ''),
        selection: const TextSelection.collapsed(offset: 0),
      ),
      focusNode: FocusNode(),
      scrollController: ScrollController(),
    );
    ref.onDispose(() {
      editor.controller.dispose();
      editor.focusNode.dispose();
      editor.scrollController.dispose();
    });
    return editor;
  },
);

/// The formats and list in effect at the cursor, for the toolbar. It changes
/// only when those do, not on every keystroke.
class ActiveFormattingNotifier extends Notifier<Set<Object>> {
  ActiveFormattingNotifier(this.note);

  final Note? note;

  @override
  Set<Object> build() {
    final controller = ref.watch(contentEditorProvider(note)).controller;
    void update() => state = activeFormatting(controller);
    controller.addListener(update);
    ref.onDispose(() => controller.removeListener(update));
    return activeFormatting(controller);
  }

  @override
  bool updateShouldNotify(Set<Object> previous, Set<Object> next) =>
      !setEquals(previous, next);
}

final activeFormattingProvider = NotifierProvider.autoDispose
    .family<ActiveFormattingNotifier, Set<Object>, Note?>(
      ActiveFormattingNotifier.new,
    );
