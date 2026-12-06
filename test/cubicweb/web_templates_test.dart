import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/utils/web_templates.dart';

void main() {
  test('every starter template builds a complete offline project', () {
    expect(webTemplates.length, greaterThanOrEqualTo(4));
    for (final template in webTemplates) {
      final files = template.buildFiles('Demo Site');
      expect(files.containsKey('index.html'), isTrue,
          reason: '${template.id} must have an entry page');
      expect(files.containsKey('README.md'), isTrue,
          reason: '${template.id} must document itself');

      final html = files['index.html']!;
      expect(html.toLowerCase(), startsWith('<!doctype html>'),
          reason: '${template.id} must be a real HTML document');
      expect(html, contains('viewport'),
          reason: '${template.id} must be responsive');
      expect(html, contains('Demo Site'),
          reason: '${template.id} must use the project name');
      // Styles/scripts may be inline or in linked project files.
      final allFiles = files.values.join('\n');
      expect(html.contains('<style') || files.containsKey('styles.css'), isTrue,
          reason: '${template.id} must ship styles (inline or styles.css)');
      expect(html.contains('<script') || files.containsKey('app.js'), isTrue,
          reason: '${template.id} must ship scripts (inline or app.js)');
      expect(allFiles, contains('addEventListener'),
          reason: '${template.id} should include a real interaction');
      // Must not depend on external assets — the preview has to work offline.
      expect(html, isNot(contains('http://')));
      expect(html, isNot(contains('https://')));
      expect(template.prompt.trim(), isNotEmpty);
      expect(template.tagline.trim(), isNotEmpty);
    }
  });

  test('template ids and accents are unique', () {
    final ids = webTemplates.map((t) => t.id).toSet();
    expect(ids.length, webTemplates.length);
    final colors = webTemplates.map((t) => t.accent.toARGB32()).toSet();
    expect(colors.length, webTemplates.length);
  });

  test('interactive templates ship working JavaScript', () {
    for (final template in webTemplates) {
      final allFiles = template.buildFiles('X').values.join('\n');
      expect(allFiles, contains('addEventListener'),
          reason: '${template.id} should include a real interaction');
      expect(allFiles, isNot(contains('lorem ipsum')));
      expect(allFiles, isNot(contains('TODO')));
    }
  });

  test('blank scratch template ships a clean multi-file scaffold', () {
    final blank = webTemplates.firstWhere((t) => t.id == 'blank');
    final files = blank.buildFiles('My Site');
    expect(files.keys, containsAll(<String>['index.html', 'styles.css', 'app.js']));
    expect(files['index.html'], contains('href="styles.css"'));
    expect(files['index.html'], contains('src="app.js"'));
    expect(files['index.html'], contains('<main'));
    expect(files['index.html'], isNot(contains('lorem ipsum')));
  });
}
