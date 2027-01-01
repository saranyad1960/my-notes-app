/// Note content is stored as Markdown. This reads it as plain text plus a style
/// per character, and writes it back.
library;

const bold = 1;
const italic = 2;
const underline = 4;
const heading = 8;

/// Checklist boxes in the decoded text, as private-use characters.
const unchecked = '\uE000';
const checked = '\uE001';
const bullet = '•';

typedef StyledText = ({String text, List<int> styles});

/// Markers in the order they are opened.
const _markers = [
  (bold, '**', '**'),
  (italic, '*', '*'),
  (underline, '<u>', '</u>'),
];

/// Line starts as stored and as decoded. The longer ones come first.
const _lineStarts = [
  ('- [ ] ', '$unchecked '),
  ('- [x] ', '$checked '),
  ('- ', '$bullet '),
];

const _headingStart = '## ';

/// The text of [markdown] without its symbols, for previews.
String plainText(String markdown) => decodeMarkdown(
  markdown,
).text.replaceAll('$unchecked ', '').replaceAll('$checked ', '');

StyledText decodeMarkdown(String markdown) {
  final text = StringBuffer();
  final styles = <int>[];
  for (final (i, stored) in markdown.split('\n').indexed) {
    if (i > 0) {
      text.write('\n');
      styles.add(0);
    }
    var line = stored;
    var base = 0;
    if (line.startsWith(_headingStart)) {
      line = line.substring(_headingStart.length);
      base = heading;
    }
    for (final (from, to) in _lineStarts) {
      if (line.startsWith(from)) {
        line = to + line.substring(from.length);
        break;
      }
    }
    _decodeInline(line, base, text, styles);
  }
  return (text: text.toString(), styles: styles);
}

bool _isSpace(String line, int i) =>
    i < 0 || i >= line.length || line[i].trim().isEmpty;

/// A marker only counts when it has a partner on its line and hugs the text,
/// so a lone "*" stays a "*".
bool _hasCloser(String line, int from, String close) {
  for (
    var i = line.indexOf(close, from + 1);
    i >= 0;
    i = line.indexOf(close, i + 1)
  ) {
    if (!_isSpace(line, i - 1) && line[i - 1] != r'\') return true;
  }
  return false;
}

void _decodeInline(String line, int base, StringBuffer text, List<int> styles) {
  var style = base;
  var i = 0;
  void write(String chars) {
    text.write(chars);
    styles.addAll(List.filled(chars.length, style));
  }

  outer:
  while (i < line.length) {
    if (line[i] == r'\' &&
        i + 1 < line.length &&
        r'\*<'.contains(line[i + 1])) {
      write(line[i + 1]);
      i += 2;
      continue;
    }
    for (final (flag, open, close) in _markers) {
      final on = style & flag != 0;
      final marker = on ? close : open;
      if (!line.startsWith(marker, i)) continue;
      final after = i + marker.length;
      if (on
          ? !_isSpace(line, i - 1)
          : !_isSpace(line, after) && _hasCloser(line, after, close)) {
        style ^= flag;
      } else {
        write(marker);
      }
      i = after;
      continue outer;
    }
    write(line[i]);
    i++;
  }
}

String encodeMarkdown(String text, List<int> styles) {
  var offset = 0;
  final lines = <String>[];
  for (final line in text.split('\n')) {
    lines.add(_encodeLine(line, styles.sublist(offset, offset + line.length)));
    offset += line.length + 1;
  }
  return lines.join('\n');
}

String _encodeLine(String line, List<int> styles) {
  final isHeading = styles.any((style) => style & heading != 0);
  var start = 0;
  var prefix = isHeading ? _headingStart : '';
  for (final (stored, edited) in _lineStarts) {
    if (line.startsWith(edited)) {
      prefix += stored;
      start = edited.length;
      break;
    }
  }
  final body = line.substring(start);
  final inline = [for (final style in styles.sublist(start)) style & ~heading];
  _trimStyles(body, inline);

  // Escape only when the plain form would be read back differently.
  final plain = _mark(body, inline, escape: false);
  final read = StringBuffer();
  final readStyles = <int>[];
  _decodeInline(plain, 0, read, readStyles);
  final same =
      read.toString() == body &&
      Iterable.generate(body.length).every((i) => readStyles[i] == inline[i]);
  return prefix + (same ? plain : _mark(body, inline, escape: true));
}

/// Spaces are only styled inside a styled run, keeping markers next to words.
void _trimStyles(String body, List<int> styles) {
  var i = 0;
  while (i < body.length) {
    if (!_isSpace(body, i)) {
      i++;
      continue;
    }
    var end = i;
    while (end < body.length && _isSpace(body, end)) {
      end++;
    }
    final around =
        (i > 0 ? styles[i - 1] : 0) & (end < body.length ? styles[end] : 0);
    styles.fillRange(i, end, around);
    i = end;
  }
}

String _mark(String body, List<int> styles, {required bool escape}) {
  final out = StringBuffer();
  var current = 0;
  void switchTo(int next) {
    if (next == current) return;
    for (final (flag, _, close) in _markers.reversed) {
      if (current & flag != 0) out.write(close);
    }
    for (final (flag, open, _) in _markers) {
      if (next & flag != 0) out.write(open);
    }
    current = next;
  }

  for (var i = 0; i < body.length; i++) {
    switchTo(styles[i]);
    final char = body[i];
    final special =
        char == r'\' ||
        char == '*' ||
        body.startsWith('<u>', i) ||
        body.startsWith('</u>', i);
    if (escape && special) out.write(r'\');
    out.write(char);
  }
  switchTo(0);
  return out.toString();
}
