import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/runtime/framework_runtime.dart';
import 'package:cubiclm/services/runtime/project_detector.dart';

void main() {
  group('detectProject — expanded frameworks', () {
    test('Nuxt via dependency', () {
      expect(
        detectProject({'package.json': '{"dependencies":{"nuxt":"^3"}}'}),
        ProjectKind.nuxt,
      );
    });

    test('SvelteKit via svelte.config.js', () {
      expect(
        detectProject({
          'package.json': '{"devDependencies":{"@sveltejs/kit":"^2"}}',
          'svelte.config.js': 'export default {}',
        }),
        ProjectKind.svelteKit,
      );
    });

    test('Astro via config file', () {
      expect(
        detectProject({
          'package.json': '{"dependencies":{"astro":"^4"}}',
          'astro.config.mjs': 'export default {}',
        }),
        ProjectKind.astro,
      );
    });

    test('Angular via angular.json', () {
      expect(
        detectProject({
          'package.json': '{"dependencies":{"@angular/core":"^17"}}',
          'angular.json': '{}',
        }),
        ProjectKind.angular,
      );
    });

    test('PHP via index.php', () {
      expect(detectProject({'index.php': '<?php echo 1;'}),
          ProjectKind.phpSite);
    });

    test('Python via app.py', () {
      expect(detectProject({'app.py': 'print(1)'}), ProjectKind.pythonSite);
    });

    test('dev-server need: node, PHP and Python all true, static false', () {
      expect(projectNeedsDevServer(ProjectKind.vite), isTrue);
      expect(projectNeedsDevServer(ProjectKind.astro), isTrue);
      expect(projectNeedsDevServer(ProjectKind.phpSite), isTrue);
      expect(projectNeedsDevServer(ProjectKind.pythonSite), isTrue);
      expect(projectNeedsDevServer(ProjectKind.staticSite), isFalse);
    });
  });

  group('adapters', () {
    test('every adapter has a label and kind-matched runtime', () {
      for (final kind in ProjectKind.values) {
        // `unknown` intentionally shares the static adapter.
        if (kind == ProjectKind.unknown) continue;
        final rt = runtimeFor(kind);
        expect(rt.kind, kind);
        expect(rt.label, isNotEmpty);
      }
    });

    test('Node adapters bind loopback + the requested port', () {
      for (final kind in [
        ProjectKind.vite,
        ProjectKind.nextjs,
        ProjectKind.astro,
        ProjectKind.nuxt,
        ProjectKind.svelteKit,
        ProjectKind.angular,
      ]) {
        final args = runtimeFor(kind).devArgs(4321);
        expect(args.join(' '), contains('4321'), reason: '$kind');
        expect(args.join(' '), contains('127.0.0.1'), reason: '$kind');
      }
    });

    test('PHP serves public/ when it exists, project root otherwise',
        () async {
      final tmp = Directory.systemTemp.createTempSync('clm_php_');
      try {
        final rt = runtimeFor(ProjectKind.phpSite);
        final root = rt.devArgsFor(tmp.path, 8080);
        expect(root, contains('-t'));
        expect(root.last, tmp.path);

        Directory('${tmp.path}/public').createSync();
        final withPublic = rt.devArgsFor(tmp.path, 8080);
        expect(withPublic.last, '${tmp.path}/public');
      } finally {
        tmp.deleteSync(recursive: true);
      }
    });

    test('Python picks Flask only when the app really is Flask', () async {
      final tmp = Directory.systemTemp.createTempSync('clm_py_');
      try {
        final rt = runtimeFor(ProjectKind.pythonSite);
        expect(rt.devArgsFor(tmp.path, 5000).join(' '),
            contains('http.server'));

        File('${tmp.path}/app.py')
            .writeAsStringSync('from flask import Flask\napp = Flask(__name__)');
        expect(rt.devArgsFor(tmp.path, 5000).join(' '), contains('flask'));
      } finally {
        tmp.deleteSync(recursive: true);
      }
    });
  });
}
