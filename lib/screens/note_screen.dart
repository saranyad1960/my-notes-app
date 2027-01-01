import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/content_editor_provider.dart';
import '../providers/notes_provider.dart';
import '../services/notes_api.dart';
import '../theme/app_theme.dart';
import '../utils/quill_markdown.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/auth_background.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/formatted_text_field.dart';
import '../widgets/labeled_field.dart';
import '../widgets/primary_button.dart';
import '../widgets/retry_button.dart';
import '../widgets/shimmer.dart';
import '../widgets/shimmer_box.dart';
import '../widgets/tag_dropdown.dart';

/// Runs a save or delete, then closes the screen if it worked.
Future<void> _finish(
  BuildContext context,
  WidgetRef ref,
  Future<String?> Function(NoteActions) action,
) async {
  FocusScope.of(context).unfocus();
  final error = await action(ref.read(noteActionsProvider.notifier));
  if (!context.mounted) return;
  if (error == null) {
    Navigator.pop(context);
  } else {
    AppSnackbar.error(context, error);
  }
}

/// Adds a note, or views, edits and deletes an existing one.
class NoteScreen extends ConsumerWidget {
  /// Null for a new note.
  final int? noteId;
  const NoteScreen({super.key, this.noteId});

  static void open(BuildContext context, [Note? note]) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => NoteScreen(noteId: note?.id)),
  );

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this note?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await _finish(context, ref, (actions) => actions.delete(noteId!));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(noteActionsProvider);
    final idle = busy == NoteBusy.none;
    final id = noteId;
    final delete = IconButton(
      tooltip: 'Delete note',
      icon: const Icon(Icons.delete_outline),
      onPressed: idle ? () => _confirmDelete(context, ref) : null,
    );
    // Watched together, so the note and the tags load side by side.
    final note = id == null ? null : ref.watch(noteProvider(id));
    final tags = ref.watch(tagsProvider);
    // Only the first load: a retry must not replace a form being filled in.
    final loadingTags = tags.isLoading && !tags.hasValue && !tags.hasError;
    ref.listen(tagsProvider, AppSnackbar.onLoadError(context));
    if (id != null) {
      ref.listen(noteProvider(id), AppSnackbar.onLoadError(context));
    }
    return PopScope(
      canPop: idle,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: Text(id == null ? 'Create note' : 'Edit note'),
          actions: [
            if (id != null)
              busy == NoteBusy.deleting ? Shimmer(child: delete) : delete,
          ],
        ),
        body: AuthBackground(
          child: loadingTags
              ? const _NoteShimmer()
              : note == null
              ? const _NoteForm()
              : note.when(
                  skipLoadingOnRefresh: false,
                  loading: () => const _NoteShimmer(),
                  error: (_, _) => Center(
                    child: RetryButton(
                      label: 'Could not load the note. Tap to retry',
                      onPressed: () => ref.invalidate(noteProvider(id!)),
                    ),
                  ),
                  data: (note) => _NoteForm(note: note),
                ),
        ),
      ),
    );
  }
}

/// Placeholder shaped like the form while the note and tags load.
class _NoteShimmer extends StatelessWidget {
  const _NoteShimmer();

  @override
  Widget build(BuildContext context) => const SingleChildScrollView(
    padding: EdgeInsets.all(20),
    child: Column(
      spacing: 24,
      children: [
        ShimmerBox(width: double.infinity, height: 56),
        ShimmerBox(width: double.infinity, height: 280),
        ShimmerBox(width: double.infinity, height: 56),
        ShimmerBox(width: double.infinity, height: 56),
      ],
    ),
  );
}

/// The note's fields, filling the screen, with Save kept at the bottom.
class _NoteForm extends ConsumerStatefulWidget {
  final Note? note;
  const _NoteForm({this.note});

  @override
  ConsumerState<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends ConsumerState<_NoteForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.note?.title);
  late final _url = TextEditingController(text: widget.note?.url);

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final editor = ref.read(contentEditorProvider(widget.note));
    final note = Note(
      id: widget.note?.id,
      title: _title.text.trim(),
      content: markdownFromDocument(editor.controller.document).trim(),
      tags: ref.read(noteTagsProvider(widget.note)).toList(),
      url: _url.text.trim(),
    );
    final saved = _asSaved();
    if (saved != null && note.changesFrom(saved).isEmpty) {
      Navigator.pop(context);
      return;
    }
    _finish(context, ref, (actions) => actions.save(note, saved: saved));
  }

  /// The loaded note, written the way this form would write it, so that only
  /// real edits count as changes.
  Note? _asSaved() {
    final note = widget.note;
    if (note == null) return null;
    return Note(
      id: note.id,
      title: note.title.trim(),
      content: markdownFromDocument(documentFromMarkdown(note.content)).trim(),
      tags: note.tags,
      url: note.url.trim(),
    );
  }

  String? _requireSomething(String? _) =>
      [
        _title.text,
        ref
            .read(contentEditorProvider(widget.note))
            .controller
            .document
            .toPlainText(),
        _url.text,
      ].every((text) => text.trim().isEmpty)
      ? 'Add a title, content or link.'
      : null;

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(noteActionsProvider);
    final selected = ref.watch(noteTagsProvider(widget.note));
    final savedUrl = widget.note?.url ?? '';
    // Keeps the editor alive for as long as the form.
    ref.watch(contentEditorProvider(widget.note));

    return Theme(
      data: AppTheme.noteFields(Theme.of(context)),
      child: _fields(busy, selected, savedUrl),
    );
  }

  Widget _fields(NoteBusy busy, Set<NoteTag> selected, String savedUrl) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  LabeledField(
                    icon: Icons.title,
                    heading: 'Title',
                    child: AuthTextField(
                      hint: 'Enter a title',
                      controller: _title,
                      formatters: [LengthLimitingTextInputFormatter(200)],
                      validator: _requireSomething,
                    ),
                  ),
                  LabeledField(
                    icon: Icons.notes,
                    heading: 'Content',
                    child: FormattedTextField(
                      note: widget.note,
                      hint: 'Write your note',
                    ),
                  ),
                  LabeledField(
                    icon: Icons.sell_outlined,
                    heading: 'Tags',
                    child: _tagField(selected),
                  ),
                  LabeledField(
                    icon: Icons.link,
                    heading: 'Link',
                    child: AuthTextField(
                      hint: 'https://example.com',
                      controller: _url,
                      keyboardType: TextInputType.url,
                    ),
                  ),
                  if (savedUrl.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () =>
                            Clipboard.setData(ClipboardData(text: savedUrl)),
                        icon: const Icon(Icons.copy, size: 18),
                        label: const Text('Copy link'),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: PrimaryButton(
              text: 'Save',
              onPressed: busy == NoteBusy.deleting ? null : _save,
              isLoading: busy == NoteBusy.saving,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tagField(Set<NoteTag> selected) => ref
      .watch(tagsProvider)
      .when(
        // A reload keeps the open list; only a retry after an error shimmers.
        skipLoadingOnRefresh: ref.read(tagsProvider).hasValue,
        loading: () => const ShimmerBox(width: double.infinity, height: 56),
        error: (_, _) => Align(
          alignment: Alignment.centerLeft,
          child: RetryButton(
            label: 'Could not load tags. Tap to retry',
            onPressed: () => ref.invalidate(tagsProvider),
          ),
        ),
        data: (tags) => TagDropdown(
          // The note's own tags stay listed even if the list misses one.
          options: {...tags, ...selected}.toList(),
          selected: selected,
          onToggle: ref.read(noteTagsProvider(widget.note).notifier).toggle,
        ),
      );
}
