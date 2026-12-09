import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/utils/syntax_highlight.dart';
import 'package:cubiclm/views/cubicweb/file_card_models.dart';

void main() {
  test('editor theme presets resolve and are distinct', () {
    expect(editorThemeById('auto'), isNull);
    expect(editorThemeById(null), isNull);
    expect(editorThemeById('nope'), isNull);
    final ids = kEditorThemes.map((t) => t.id).toSet();
    expect(ids.length, kEditorThemes.length, reason: 'ids must be unique');
    expect(ids, containsAll(['vscode_dark', 'one_dark', 'dracula', 'monokai', 'light_plus']));
    for (final t in kEditorThemes) {
      expect(editorThemeById(t.id), same(t));
      // plain text must differ from the editor background (readable).
      expect(t.plain, isNot(t.bg), reason: '${t.id} plain on bg');
      expect(t.keyword, isNot(t.plain), reason: '${t.id} keyword distinct');
    }
  });

  test('highlight uses preset palette colors', () {
    final dracula = editorThemeById('dracula')!;
    final tokens = highlight('const x = 1;', 'a.js',
        isDark: true, palette: SyntaxPalette(true, spec: dracula));
    expect(tokens.any((t) => t.text.contains('const') && t.color == dracula.keyword),
        isTrue);
    // Auto palette still works for both brightnesses.
    expect(highlight('const x = 1;', 'a.js', isDark: false), isNotEmpty);
    expect(highlight('const x = 1;', 'a.js', isDark: true), isNotEmpty);
  });

  testWidgets('LineNumberWrapper numbers from startLine', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: LineNumberWrapper(
        content: 'a\nb\nc',
        startLine: 206,
        isDark: false,
        child: Text('x'),
      ),
    ));
    expect(find.text('206'), findsOneWidget);
    expect(find.text('207'), findsOneWidget);
    expect(find.text('208'), findsOneWidget);
  });

  testWidgets('syntax controller re-tokenizes when themeSpec changes',
      (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) {
        ctx = c;
        return const SizedBox.shrink();
      }),
    ));
    final c = SyntaxHighlightingController(text: 'const x = 1;', path: 'a.js');
    c.isDark = true;
    final before = c.buildTextSpan(context: ctx, withComposing: false);
    c.themeSpec = editorThemeById('monokai');
    final after = c.buildTextSpan(context: ctx, withComposing: false);
    expect(after.toPlainText(), before.toPlainText());
    final monokaiKeyword = editorThemeById('monokai')!.keyword;
    final spanText = after;
    final hasMonokai = spanText.children
        ?.whereType<TextSpan>()
        .any((s) => s.style?.color == monokaiKeyword);
    expect(hasMonokai, isTrue);
  });
}
