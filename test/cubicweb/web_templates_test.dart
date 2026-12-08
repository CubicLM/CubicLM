import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/utils/web_templates.dart';

/// Framework entry files accepted per template (static index.html or
/// the framework's own entry point).
const _entryCandidates = [
  'index.html',
  'app/page.jsx',
  'src/routes/+page.svelte',
  'src/pages/index.astro',
  'app.vue',
  'index.php',
  'app.py',
  'src/index.html',
];

/// Templates that must work fully offline (no CDN asset references).
const _offlineIds = {'blank', 'startup', 'portfolio', 'restaurant', 'dashboard'};

/// Markers proving a template ships a real interaction/demo.
const _interactionMarkers = [
  'addEventListener',
  'useState',
  'createApp',
  'v-for',
  'on:click',
  '{#each}',
  'ref(',
  '(click)',
  'foreach',
  'for p in',
  '@click',
  '.map(',
];

void main() {
  test('every starter template builds a complete project', () {
    expect(webTemplates.length, greaterThanOrEqualTo(13));
    for (final template in webTemplates) {
      final files = template.buildFiles('Demo Site');
      final entryKey = _entryCandidates.firstWhere(
        files.containsKey,
        orElse: () => '',
      );
      expect(entryKey, isNotEmpty,
          reason: '${template.id} must have an entry page');
      expect(files.containsKey('README.md'), isTrue,
          reason: '${template.id} must document itself');

      final allFiles = files.values.join('\n');
      expect(allFiles, contains('Demo Site'),
          reason: '${template.id} must use the project name');
      expect(allFiles, isNot(contains('{{NAME}}')),
          reason: '${template.id} must substitute the project name everywhere');
      expect(
        _interactionMarkers.any(allFiles.contains),
        isTrue,
        reason: '${template.id} should include a real interaction/demo',
      );
      expect(template.prompt.trim(), isNotEmpty);
      expect(template.tagline.trim(), isNotEmpty);
      expect(template.framework.trim(), isNotEmpty);

      if (_offlineIds.contains(template.id)) {
        final html = files['index.html']!;
        expect(html.toLowerCase(), startsWith('<!doctype html>'),
            reason: '${template.id} must be a real HTML document');
        expect(html, contains('viewport'),
            reason: '${template.id} must be responsive');
        // Styles/scripts may be inline or in linked project files.
        expect(html.contains('<style') || files.containsKey('styles.css'), isTrue,
            reason: '${template.id} must ship styles (inline or styles.css)');
        expect(html.contains('<script') || files.containsKey('app.js'), isTrue,
            reason: '${template.id} must ship scripts (inline or app.js)');
        // Offline starters must not depend on external assets.
        expect(html, isNot(contains('http://')));
        expect(html, isNot(contains('https://')));
      }
    }
  });

  test('template ids and accents are unique', () {
    final ids = webTemplates.map((t) => t.id).toSet();
    expect(ids.length, webTemplates.length);
    final colors = webTemplates.map((t) => t.accent.toARGB32()).toSet();
    expect(colors.length, webTemplates.length);
  });

  test('framework showcase templates cover every builder framework', () {
    final frameworks = webTemplates.map((t) => t.framework).toSet();
    for (final f in [
      'Single HTML',
      'HTML + CSS + JS',
      'React (Vite)',
      'Next.js',
      'Vue 3',
      'SvelteKit',
      'Astro',
      'Nuxt',
      'Angular',
      'PHP',
      'Python (Flask)',
    ]) {
      // HTML + CSS + JS is shown by the blank/multi-file starters.
      if (f == 'HTML + CSS + JS') {
        expect(
          webTemplates.any((t) =>
              t.buildFiles('X').containsKey('styles.css') &&
              t.buildFiles('X').containsKey('app.js')),
          isTrue,
          reason: 'a multi-file HTML/CSS/JS starter must exist',
        );
        continue;
      }
      expect(frameworks, contains(f), reason: 'missing template for $f');
    }
  });

  test('interactive templates ship working JavaScript', () {
    for (final template in webTemplates) {
      final allFiles = template.buildFiles('X').values.join('\n');
      expect(_interactionMarkers.any(allFiles.contains), isTrue,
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

  test('react and vue starters use their component models', () {
    final react = webTemplates.firstWhere((t) => t.id == 'react');
    final reactFiles = react.buildFiles('X');
    expect(reactFiles.keys, containsAll(<String>[
      'index.html',
      'src/main.jsx',
      'src/App.jsx',
      'src/components/Counter.jsx',
      'src/components/TaskItem.jsx',
      'package.json',
    ]));
    expect(reactFiles['src/main.jsx'], contains('createRoot'));
    expect(reactFiles['src/App.jsx'], contains('useState'));
    expect(reactFiles['package.json'], contains('"react"'));
    expect(reactFiles['index.html'], contains('/src/main.jsx'));
    expect(react.framework, 'React (Vite)');

    final vue = webTemplates.firstWhere((t) => t.id == 'vue');
    final vueFiles = vue.buildFiles('X');
    expect(vueFiles.keys, containsAll(<String>[
      'index.html',
      'src/main.js',
      'src/App.vue',
      'src/components/ProductCard.vue',
      'package.json',
    ]));
    expect(vueFiles['src/main.js'], contains('createApp'));
    expect(vueFiles['src/App.vue'], contains('computed'));
    expect(vueFiles['src/App.vue'], contains('v-for'));
    expect(vueFiles['src/components/ProductCard.vue'], contains('defineProps'));
    expect(vue.framework, 'Vue 3');
  });
}
