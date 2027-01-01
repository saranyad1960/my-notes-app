/// What the formatting toolbar does to the editor.
library;

import 'package:flutter_quill/flutter_quill.dart';

enum TextFormat { bold, italic, underline, heading }

enum LineList { bulleted, numbered, checklist }

const _attributes = {
  TextFormat.bold: Attribute.bold,
  TextFormat.italic: Attribute.italic,
  TextFormat.underline: Attribute.underline,
  TextFormat.heading: Attribute.h2,
};

String? _list(QuillController controller) =>
    controller.getSelectionStyle().attributes[Attribute.list.key]?.value
        as String?;

/// The [TextFormat]s and the [LineList] in effect at the cursor.
Set<Object> activeFormatting(QuillController controller) {
  final style = controller.getSelectionStyle().attributes;
  return {
    for (final MapEntry(:key, :value) in _attributes.entries)
      if (style[value.key]?.value != null) key,
    ?switch (_list(controller)) {
      'bullet' => LineList.bulleted,
      'ordered' => LineList.numbered,
      'checked' || 'unchecked' => LineList.checklist,
      _ => null,
    },
  };
}

void toggleFormat(QuillController controller, TextFormat format) {
  final attribute = _attributes[format]!;
  final active = activeFormatting(controller).contains(format);
  controller.formatSelection(
    active ? Attribute.clone(attribute, null) : attribute,
  );
}

/// Puts the selected lines in [list], or takes them out. A checklist is ticked
/// before it is removed.
void toggleList(QuillController controller, LineList list) {
  final current = _list(controller);
  final next = switch (list) {
    LineList.bulleted => current == 'bullet' ? null : Attribute.ul,
    LineList.numbered => current == 'ordered' ? null : Attribute.ol,
    LineList.checklist => switch (current) {
      'unchecked' => Attribute.checked,
      'checked' => null,
      _ => Attribute.unchecked,
    },
  };
  controller.formatSelection(next ?? Attribute.clone(Attribute.ul, null));
}
