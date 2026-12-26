import 'package:flutter/material.dart';
import '../services/notes_api.dart';

/// One note in a list. No backdrop blur, so long lists stay cheap to draw.
class NoteCard extends StatelessWidget {
  final Note note;
  final VoidCallback onTap;

  /// Extra line under the heading, e.g. "Edited · 10:30".
  final String? caption;
  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final heading = [
      note.title,
      note.content,
      note.url,
    ].firstWhere((text) => text.isNotEmpty, orElse: () => 'Untitled');
    final preview = note.title.isEmpty ? '' : note.content;
    final details = [
      ?caption,
      if (preview.isNotEmpty) preview,
      if (note.tags.isNotEmpty) note.tags.replaceAll(',', ' · '),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          textColor: Colors.white,
          title: Text(
            heading,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: details.isEmpty
              ? null
              : Text(
                  details.join('\n'),
                  maxLines: caption == null ? 2 : 3,
                  overflow: TextOverflow.ellipsis,
                ),
        ),
      ),
    );
  }
}
