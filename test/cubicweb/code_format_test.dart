import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/utils/code_format.dart';
import 'package:cubiclm/controllers/agent_controller.dart';

void main() {
  group('prettyCode', () {
    test('minified HTML becomes readable indented lines', () {
      final pad = 'x' * 40;
      final min = '<!DOCTYPE html><html lang="en"><head>'
          '<meta charset="UTF-8"><title>Site Title Here</title>'
          '<style>body{margin:0;color:red}/* $pad */</style></head>'
          '<body><header><h1>Hello World</h1><p>Some body text here</p>'
          '</header></body></html>';
      final pretty = prettyCode(min, 'index.html');
      expect(pretty.split('\n').length, greaterThan(8));
      expect(pretty, contains('<!DOCTYPE html>'));
      expect(pretty, isNot(contains('<h1>Hello World</h1>')));
      expect(pretty, contains('Hello World'));
    });

    test('already-formatted files pass through untouched', () {
      final formatted = List.generate(
              40, (i) => '  <p>line $i with some reasonable text content</p>')
          .join('\n');
      expect(prettyCode(formatted, 'index.html'), formatted);
    });

    test('short files are left alone', () {
      const tiny = '<html><body>hi</body></html>';
      expect(prettyCode(tiny, 'index.html'), tiny);
    });

    test('CSS braces and semicolons become lines', () {
      const css = 'body{margin:0;padding:0;color:#333;font-family:sans-serif}'
          '.card{display:flex;gap:16px;background:white}'
          '.card:hover{transform:scale(1.02);box-shadow:0 4px 12px rgba(0,0,0,0.1)}';
      final pretty = prettyCode(css, 'styles.css');
      expect(pretty.split('\n').length, greaterThan(6));
      expect(pretty, contains('body'));
      expect(pretty, contains('margin:'));
    });

    test('JS strings with braces are preserved', () {
      final pad = 'y' * 30;
      final js = 'function greet(name){const msg="hello {world}";'
          'if(name){return msg+" "+name;}return msg;}'
          'const x="$pad";console.log(greet("a;b"));';
      final pretty = prettyCode(js, 'app.js');
      expect(pretty, contains('hello {world}'));
      expect(pretty, contains('a;b'));
      expect(pretty.split('\n').length, greaterThan(4));
    });

    test('unknown extensions are returned unchanged', () {
      final src = 'x' * 2000;
      expect(prettyCode(src, 'notes.txt'), src);
    });
  });

  group('parseVerifyVerdict', () {
    test('ok verdict yields no issues', () {
      expect(parseVerifyVerdict('{"ok": true, "issues": []}'), isEmpty);
    });

    test('issues are extracted, capped at five, prose tolerated', () {
      final raw =
          'Here is my review: {"ok": false, "issues": ["a", "b", "c", "d", "e", "f"]} done';
      final issues = parseVerifyVerdict(raw);
      expect(issues.length, 5);
      expect(issues.first, 'a');
    });

    test('garbage reply defaults to ok', () {
      expect(parseVerifyVerdict('Looks great overall!'), isEmpty);
    });
  });
}
