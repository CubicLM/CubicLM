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
      expect(html, contains('<style>'));
      expect(html, contains('<script>'));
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
      final html = template.buildFiles('X')['index.html']!;
      expect(html, contains('addEventListener'),
          reason: '${template.id} should include a real interaction');
      expect(html, isNot(contains('lorem ipsum')));
      expect(html, isNot(contains('TODO')));
    }
  });
}
