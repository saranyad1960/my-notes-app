/// Converts between the editor's document and the Markdown a note is saved as.
library;

import 'package:flutter_quill/flutter_quill.dart';
import 'markdown_text.dart' as md;

typedef StyledLine = ({String text, List<int> styles});

const _inline = [
  (md.bold, 'bold'),
  (md.italic, 'italic'),
  (md.underline, 'underline'),
];

/// A line's list marker in the decoded text, and the editor's name for it.
final _listStarts = [
  (RegExp('^${md.bullet} '), 'bullet'),
  (RegExp('^${md.unchecked} '), 'unchecked'),
  (RegExp('^${md.checked} '), 'checked'),
  (RegExp(r'^[0-9]+\. '), 'ordered'),
];

Document documentFromMarkdown(String markdown) {
  final decoded = md.decodeMarkdown(markdown);
  final ops = <Map<String, dynamic>>[];
  var offset = 0;
  for (final line in decoded.text.split('\n')) {
    final styles = decoded.styles.sublist(offset, offset + line.length);
    offset += line.length + 1;

    var start = 0;
    final block = <String, dynamic>{
      if (styles.any((style) => style & md.heading != 0)) 'header': 2,
    };
    for (final (marker, list) in _listStarts) {
      final match = marker.firstMatch(line);
      if (match == null) continue;
      start = match.end;
      block['list'] = list;
      break;
    }

    while (start < line.length) {
      final style = styles[start];
      var end = start + 1;
      while (end < line.length && styles[end] == style) {
        end++;
      }
      final attributes = {
        for (final (flag, name) in _inline)
          if (style & flag != 0) name: true,
      };
      ops.add({
        'insert': line.substring(start, end),
        if (attributes.isNotEmpty) 'attributes': attributes,
      });
      start = end;
    }
    ops.add({'insert': '\n', if (block.isNotEmpty) 'attributes': block});
  }
  return Document.fromJson(ops);
}

/// Formatting Markdown has no room for, such as pasted colours, is dropped.
String markdownFromDocument(Document document) {
  final lines = <StyledLine>[];
  var line = StringBuffer();
  var styles = <int>[];
  var number = 0;

  void endLine(Map<String, dynamic> block) {
    final list = block['list'];
    number = list == 'ordered' ? number + 1 : 0;
    final marker = switch (list) {
      'bullet' => '${md.bullet} ',
      'ordered' => '$number. ',
      'unchecked' => '${md.unchecked} ',
      'checked' => '${md.checked} ',
      _ => '',
    };
    final heading = block['header'] == null ? 0 : md.heading;
    lines.add((
      text: '$marker$line',
      styles: [
        ...List.filled(marker.length, heading),
        for (final style in styles) style | heading,
      ],
    ));
    line = StringBuffer();
    styles = [];
  }

  for (final op in document.toDelta().toJson()) {
    final insert = op['insert'];
    // Pasted images and the like can't be saved.
    if (insert is! String) continue;
    final attributes = (op['attributes'] as Map<String, dynamic>?) ?? const {};
    for (final (i, part) in insert.split('\n').indexed) {
      if (i > 0) endLine(attributes);
      var style = 0;
      for (final (flag, name) in _inline) {
        if (attributes[name] == true) style |= flag;
      }
      line.write(part);
      styles.addAll(List.filled(part.length, style));
    }
  }
  return md.encodeMarkdown(lines.map((line) => line.text).join('\n'), [
    for (final (i, line) in lines.indexed) ...[if (i > 0) 0, ...line.styles],
  ]);
}
