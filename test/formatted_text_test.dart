import 'package:app_frontend/utils/markdown_text.dart';
import 'package:app_frontend/utils/quill_formatting.dart';
import 'package:app_frontend/utils/quill_markdown.dart';
import 'package:app_frontend/widgets/format_toolbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';

QuillController _editor([String markdown = '']) => QuillController(
  document: documentFromMarkdown(markdown),
  selection: const TextSelection.collapsed(offset: 0),
);

/// Types [text] at the cursor, one character at a time, as a keyboard would.
void _type(QuillController c, String text) {
  for (final char in text.split('')) {
    final at = c.selection.start;
    c.replaceText(
      at,
      c.selection.end - at,
      char,
      TextSelection.collapsed(offset: at + 1),
    );
  }
}

void _select(QuillController c, int start, [int? end]) => c.updateSelection(
  TextSelection(baseOffset: start, extentOffset: end ?? start),
  ChangeSource.local,
);

String _markdown(QuillController c) => markdownFromDocument(c.document);

void main() {
  test('stored markdown opens without its symbols and saves unchanged', () {
    const stored =
        '## Deploy\n**Set** *this* <u>now</u> ***all***\n\n- one\n- two\n'
        '1. a\n2. b\n- [ ] milk\n- [x] eggs';
    final c = _editor(stored);

    expect(
      c.document.toPlainText(),
      'Deploy\nSet this now all\n\none\ntwo\na\nb\nmilk\neggs\n',
    );
    expect(_markdown(c), stored);
  });

  test('symbols in plain text stay as written', () {
    for (final plain in [
      '2 * 3 * 4',
      'run **/*.py',
      r'C:\temp',
      '',
      'a\n\nb',
    ]) {
      expect(_markdown(_editor(plain)), plain, reason: plain);
    }
    final c = _editor();
    _type(c, 'not *italic*');
    expect(_editor(_markdown(c)).document.toPlainText(), 'not *italic*\n');
  });

  test('typing with a style on saves it as markdown', () {
    final c = _editor();
    _type(c, 'Set ');
    toggleFormat(c, TextFormat.bold);
    expect(activeFormatting(c), {TextFormat.bold});
    _type(c, 'DEBUG ');
    toggleFormat(c, TextFormat.bold);
    _type(c, 'off');

    expect(_markdown(c), 'Set **DEBUG** off');
  });

  test('a selection is styled and unstyled, a heading by its line', () {
    final c = _editor('check the logs\nbody');
    _select(c, 10, 14);
    toggleFormat(c, TextFormat.italic);
    toggleFormat(c, TextFormat.underline);
    expect(_markdown(c), 'check the *<u>logs</u>*\nbody');

    toggleFormat(c, TextFormat.italic);
    toggleFormat(c, TextFormat.underline);
    toggleFormat(c, TextFormat.heading);
    expect(_markdown(c), '## check the logs\nbody');
    toggleFormat(c, TextFormat.heading);
    expect(_markdown(c), 'check the logs\nbody');
  });

  test('lists toggle on the selected lines and number themselves', () {
    final c = _editor('a\nb');
    _select(c, 0, 3);

    toggleList(c, LineList.bulleted);
    expect(_markdown(c), '- a\n- b');
    toggleList(c, LineList.numbered);
    expect(_markdown(c), '1. a\n2. b');
    toggleList(c, LineList.numbered);
    expect(_markdown(c), 'a\nb');
  });

  test('the checklist button ticks and then removes the box', () {
    final c = _editor('milk');

    toggleList(c, LineList.checklist);
    expect(_markdown(c), '- [ ] milk');
    toggleList(c, LineList.checklist);
    expect(_markdown(c), '- [x] milk');
    toggleList(c, LineList.checklist);
    expect(_markdown(c), 'milk');
  });

  testWidgets('toolbar buttons spread across the row', (tester) async {
    // The width inside the content box on a 360 wide phone.
    for (final width in [320.0, 600.0]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: FormatToolbar(
                  active: const {},
                  onFormat: (_) {},
                  onList: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      final row = tester.getRect(find.byType(FormatToolbar));
      final first = tester.getRect(find.byTooltip('Bold'));
      final last = tester.getRect(find.byTooltip('Checklist'));
      expect(first.left - row.left, closeTo(4, 1), reason: '$width');
      expect(row.right - last.right, closeTo(4, 1), reason: '$width');
    }
  });

  test('previews drop the markdown symbols', () {
    expect(plainText('## A **b**\n- [x] c\n- d'), 'A b\nc\n• d');
  });
}
