import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/notes_provider.dart';
import '../services/notes_api.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/auth_background.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/glass_card.dart';
import '../widgets/labeled_field.dart';
import '../widgets/primary_button.dart';
import '../widgets/shimmer.dart';

/// Adds a note, or views, edits and deletes an existing one.
class NoteScreen extends ConsumerStatefulWidget {
  final Note? note;
  const NoteScreen({super.key, this.note});

  static void open(BuildContext context, [Note? note]) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => NoteScreen(note: note)),
  );

  @override
  ConsumerState<NoteScreen> createState() => _NoteScreenState();
}

class _NoteScreenState extends ConsumerState<NoteScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.note?.title);
  late final _content = TextEditingController(text: widget.note?.content);
  late final _tags = TextEditingController(text: widget.note?.tags);
  late final _url = TextEditingController(text: widget.note?.url);

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    _tags.dispose();
    _url.dispose();
    super.dispose();
  }

  /// Runs a save or delete, then closes the screen if it worked.
  Future<void> _finish(Future<String?> Function(NoteActions) action) async {
    FocusScope.of(context).unfocus();
    final error = await action(ref.read(noteActionsProvider.notifier));
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context);
    } else {
      AppSnackbar.error(context, error);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final note = Note(
      id: widget.note?.id,
      title: _title.text.trim(),
      content: _content.text.trim(),
      tags: _tags.text.trim(),
      url: _url.text.trim(),
    );
    _finish((actions) => actions.save(note));
  }

  Future<void> _confirmDelete() async {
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
    if (confirmed == true && mounted) {
      await _finish((actions) => actions.delete(widget.note!.id!));
    }
  }

  String? _requireSomething(String? _) =>
      [_title, _content, _url].every((c) => c.text.trim().isEmpty)
      ? 'Add a title, content or link.'
      : null;

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(noteActionsProvider);
    final idle = busy == NoteBusy.none;
    final savedUrl = widget.note?.url ?? '';
    final delete = IconButton(
      tooltip: 'Delete note',
      icon: const Icon(Icons.delete_outline, color: Colors.white),
      onPressed: idle ? _confirmDelete : null,
    );
    return PopScope(
      canPop: idle,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
          title: Text(
            widget.note == null ? 'New note' : 'Note',
            style: const TextStyle(color: Colors.white),
          ),
          actions: [
            if (widget.note != null)
              busy == NoteBusy.deleting ? Shimmer(child: delete) : delete,
          ],
        ),
        body: AuthBackground(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: GlassCard(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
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
                        const SizedBox(height: 16),
                        LabeledField(
                          icon: Icons.notes,
                          heading: 'Content',
                          child: AuthTextField(
                            hint: 'Write your note',
                            controller: _content,
                            keyboardType: TextInputType.multiline,
                            minLines: 1,
                            maxLines: 6,
                          ),
                        ),
                        const SizedBox(height: 16),
                        LabeledField(
                          icon: Icons.sell_outlined,
                          heading: 'Tags',
                          child: AuthTextField(
                            hint: 'e.g. python, django',
                            controller: _tags,
                            formatters: [LengthLimitingTextInputFormatter(300)],
                          ),
                        ),
                        const SizedBox(height: 16),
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
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () => Clipboard.setData(
                              ClipboardData(text: savedUrl),
                            ),
                            icon: const Icon(Icons.copy, size: 18),
                            label: const Text('Copy link'),
                          ),
                        const SizedBox(height: 24),
                        PrimaryButton(
                          text: 'Save',
                          onPressed: busy == NoteBusy.deleting ? null : _save,
                          isLoading: busy == NoteBusy.saving,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
