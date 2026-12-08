import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/utils/web_project.dart';
import 'package:cubiclm/utils/web_scaffold.dart';

void main() {
  test('every framework has a complete preloaded skeleton', () {
    for (final fw in webFrameworks) {
      final files = frameworkScaffoldFiles(fw, 'Demo Site');
      expect(files.isNotEmpty, isTrue, reason: '$fw scaffold must exist');
      expect(files.keys, contains('README.md'),
          reason: '$fw scaffold must preload a README');
      expect(files.keys.any((k) => k.contains('node_modules')), isFalse,
          reason: '$fw must never scaffold node_modules');
      expect(files.keys.any((k) => k.contains('lock')), isFalse,
          reason: '$fw must never scaffold lockfiles');

      final all = files.values.join('\n');
      expect(all, contains('Demo Site'),
          reason: '$fw scaffold must use the project name');
      expect(all, isNot(contains('{{NAME}}')),
          reason: '$fw scaffold must substitute the project name');
      expect(all.toLowerCase(), isNot(contains('lorem ipsum')));
      expect(all, isNot(contains('TODO')));
    }
  });

  test('static skeletons wire styles.css and app.js', () {
    for (final fw in ['Single HTML', 'HTML + CSS + JS']) {
      final files = frameworkScaffoldFiles(fw, 'Demo Site');
      final html = files['index.html']!;
      expect(html.toLowerCase(), startsWith('<!doctype html>'));
      expect(html, contains('href="styles.css"'), reason: fw);
      expect(html, contains('src="app.js"'), reason: fw);
      expect(files.keys, containsAll(['styles.css', 'app.js', 'README.md']));
    }
  });

  test('node skeletons declare runnable package.json contracts', () {
    for (final fw in [
      'React (Vite)',
      'Next.js',
      'Vue 3',
      'SvelteKit',
      'Astro',
      'Nuxt',
      'Angular',
    ]) {
      final files = frameworkScaffoldFiles(fw, 'Demo Site');
      final pkg = jsonDecode(files['package.json']!) as Map<String, dynamic>;
      final scripts = pkg['scripts'] as Map<String, dynamic>;
      expect(
        scripts.containsKey('dev') || scripts.containsKey('start'),
        isTrue,
        reason: '$fw package.json needs a dev/start script',
      );
      expect(files.keys, contains('.gitignore'),
          reason: '$fw scaffold should ignore installed deps');
    }
  });

  test('framework entry contracts hold in skeletons', () {
    Map<String, String> filesOf(String fw) =>
        frameworkScaffoldFiles(fw, 'Demo Site');

    final react = filesOf('React (Vite)');
    expect(react['index.html'], contains('/src/main.jsx'));
    expect(react['src/main.jsx'], contains('createRoot'));

    final next = filesOf('Next.js');
    expect(next['app/layout.jsx'], contains('<html'));
    expect(next['app/layout.jsx'], contains('{children}'));

    final vue = filesOf('Vue 3');
    expect(vue['index.html'], contains('/src/main.js'));
    expect(vue['src/main.js'], contains('createApp'));

    final svelte = filesOf('SvelteKit');
    expect(svelte['src/app.html'], contains('%sveltekit.body%'));
    expect(svelte['src/routes/+page.svelte'], isNotEmpty);

    final astro = filesOf('Astro');
    expect(astro['src/pages/index.astro'], contains('Layout'));

    final nuxt = filesOf('Nuxt');
    expect(nuxt['app.vue'], contains('NuxtPage'));
    expect(nuxt['nuxt.config.js'], contains('defineNuxtConfig'));

    final angular = filesOf('Angular');
    expect(angular['src/main.ts'], contains('bootstrapApplication'));
    expect(angular['src/index.html'], contains('<app-root>'));
    expect(jsonDecode(angular['angular.json']!)['projects'], isNotNull);

    final php = filesOf('PHP');
    expect(php['index.php'], contains('<?php'));
    expect(php['index.php'], contains('htmlspecialchars'));

    final flask = filesOf('Python (Flask)');
    expect(flask['app.py'], contains('Flask('));
    expect(flask['app.py'], contains('@app.route'));
    expect(flask['requirements.txt']!.toLowerCase(), contains('flask'));
  });

  test('isScaffoldPath recognizes skeleton files', () {
    expect(isScaffoldPath('React (Vite)', 'package.json'), isTrue);
    expect(isScaffoldPath('React (Vite)', 'src/main.jsx'), isTrue);
    expect(isScaffoldPath('React (Vite)', 'src/pages/Anything.jsx'), isFalse);
    expect(isScaffoldPath('Single HTML', 'index.html'), isTrue);
  });
}
