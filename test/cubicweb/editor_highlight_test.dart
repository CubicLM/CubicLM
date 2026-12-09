import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cubiclm/views/cubicweb/file_card_models.dart';
import 'package:cubiclm/utils/syntax_highlight.dart';

void main() {
  group('highlight preserves source exactly (newlines included)', () {
    for (final (name, src, path) in [
      (
        'html',
        '<html>\n<head>\n<title>T</title>\n</head>\n<body>hi</body>\n</html>',
        'index.html'
      ),
      (
        'css',
        'body {\n  margin: 0;\n  color: #333;\n}\n.card { display: flex; }',
        'styles.css'
      ),
      (
        'js',
        'function f() {\n  const s = "a;b{c}";\n  return s;\n}',
        'app.js'
      ),
      (
        'json',
        '{\n  "name": "x",\n  "ok": true,\n  "n": 42\n}',
        'data.json'
      ),
    ]) {
      test(name, () {
        final joined = highlight(src, path)
            .map((t) => t.text)
            .join();
        expect(joined, src);
      });
    }
  });

  testWidgets('LineNumberWrapper keeps multiline code multiline',
      (tester) async {
    const content =
        '<html>\n<head>\n<title>T</title>\n</head>\n<body>hi</body>\n</html>';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 360,
          height: 400,
          child: LineNumberWrapper(
            content: content,
            isDark: true,
            child: SelectableText.rich(
              buildHighlightedSpan(highlight(content, 'index.html')),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    final size = tester.getSize(find.byType(SelectableText));
    expect(size.height, greaterThan(60),
        reason: '6 lines at 1.5 height should exceed 60px');
  });
}
