import 'package:flutter/material.dart';
import '../utils/quill_formatting.dart';

/// Formatting buttons above the content field. [active] ones are highlighted.
class FormatToolbar extends StatelessWidget {
  /// [TextFormat]s and the [LineList] in effect at the cursor.
  final Set<Object> active;
  final ValueChanged<TextFormat> onFormat;
  final ValueChanged<LineList> onList;
  const FormatToolbar({
    super.key,
    required this.active,
    required this.onFormat,
    required this.onList,
  });

  static const _formats = [
    (TextFormat.bold, Icons.format_bold, 'Bold'),
    (TextFormat.italic, Icons.format_italic, 'Italic'),
    (TextFormat.underline, Icons.format_underlined, 'Underline'),
    (TextFormat.heading, Icons.title, 'Heading'),
  ];

  static const _lists = [
    (LineList.bulleted, Icons.format_list_bulleted, 'Bulleted list'),
    (LineList.numbered, Icons.format_list_numbered, 'Numbered list'),
    (LineList.checklist, Icons.checklist, 'Checklist'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget button(Object kind, IconData icon, String label, VoidCallback tap) =>
        IconButton(
          tooltip: label,
          isSelected: active.contains(kind),
          icon: Icon(icon),
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            // Narrow enough for all of them to fit a phone's width.
            fixedSize: const Size(40, 40),
            minimumSize: const Size(40, 40),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            backgroundColor: active.contains(kind)
                ? colors.surfaceContainerHigh
                : null,
          ),
          onPressed: tap,
        );

    return ColoredBox(
      color: colors.surfaceContainer,
      // Spread over the full width; scrolls if a phone is too narrow.
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(4),
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth - 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final (format, icon, label) in _formats)
                  button(format, icon, label, () => onFormat(format)),
                const SizedBox(height: 24, child: VerticalDivider(width: 1)),
                for (final (list, icon, label) in _lists)
                  button(list, icon, label, () => onList(list)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
