import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/utils/web_templates.dart';

/// Deep audit of every built-in starter: local references must resolve,
/// JSON configs must parse, and each framework's entry contract must
/// hold. A starter that fails here would preview blank on a device.
void main() {
  /// Resolve a relative import/asset request against [fromPath].
  bool resolves(Map<String, String> files, String fromPath, String req) {
    var r = req.split('?').first.split('#').first;
    if (r.startsWith('/')) r = r.substring(1);
    final dir = fromPath.contains('/')
        ? fromPath.substring(0, fromPath.lastIndexOf('/'))
        : '';
    final parts = <String>[];
    for (final seg in (dir.isEmpty ? r : '$dir/$r').split('/')) {
      if (seg.isEmpty || seg == '.') continue;
      if (seg == '..') {
        if (parts.isNotEmpty) parts.removeLast();
        continue;
      }
      parts.add(seg);
    }
    final base = parts.join('/');
    const exts = ['', '.js', '.jsx', '.ts', '.tsx', '.vue', '.svelte', '.css'];
    for (final e in exts) {
      if (files.containsKey('$base$e')) return true;
    }
    for (final e in exts) {
      if (e.isNotEmpty && files.containsKey('$base/index$e')) return true;
    }
    return false;
  }

  bool isExternal(String ref) =>
      ref.startsWith('http://') ||
      ref.startsWith('https://') ||
      ref.startsWith('data:') ||
      ref.startsWith('mailto:') ||
      ref.startsWith('#') ||
      ref.startsWith('tel:');

  test('every local reference in every template resolves', () {
    for (final t in webTemplates) {
      final files = t.buildFiles('Audit Site');
      final broken = <String>[];
      files.forEach((path, content) {
        if (path.endsWith('.html') || path.endsWith('.php')) {
          for (final m in RegExp(r'''(?:src|href)="([^"]+)"''')
              .allMatches(content)) {
            final ref = m.group(1)!;
            if (isExternal(ref)) continue;
            if (!resolves(files, path, ref)) broken.add('$path -> $ref');
          }
        }
        if (path.endsWith('.css')) {
          for (final m in RegExp(r'''url\(([^)]+)\)''').allMatches(content)) {
            final ref = m.group(1)!.replaceAll('\'', '').replaceAll('"', '').trim();
            if (ref.isEmpty || isExternal(ref)) continue;
            if (!resolves(files, path, ref)) broken.add('$path -> $ref');
          }
        }
        if (RegExp(r'\.(js|jsx|ts|tsx|vue|svelte|astro)$').hasMatch(path)) {
          final imports = RegExp(r'''(?:from\s+|import\s+)['"]([^'"]+)['"]''');
          for (final m in imports.allMatches(content)) {
            final ref = m.group(1)!;
            if (!ref.startsWith('.') && !ref.startsWith('/')) continue;
            if (!resolves(files, path, ref)) broken.add('$path -> $ref');
          }
        }
      });
      expect(broken, isEmpty,
          reason: '${t.id} has unresolved references: ${broken.join(', ')}');
    }
  });

  test('every JSON config in every template parses and is runnable', () {
    for (final t in webTemplates) {
      final files = t.buildFiles('Audit Site');
      files.forEach((path, content) {
        if (path == 'package.json') {
          final decoded = jsonDecode(content) as Map<String, dynamic>;
          final scripts = decoded['scripts'] as Map<String, dynamic>? ?? {};
          expect(
            scripts.containsKey('dev') || scripts.containsKey('start'),
            isTrue,
            reason: '${t.id}/package.json needs a dev or start script',
          );
        }
        if (path.endsWith('.json')) {
          expect(() => jsonDecode(content), returnsNormally,
              reason: '${t.id}/$path must be valid JSON');
        }
        expect(content.trim(), isNotEmpty,
            reason: '${t.id}/$path must not be empty');
      });
    }
  });

  test('framework entry contracts hold', () {
    Map<String, String> filesOf(String id) =>
        webTemplates.firstWhere((t) => t.id == id).buildFiles('Audit Site');

    final react = filesOf('react');
    expect(react['index.html'], contains('/src/main.jsx'));
    expect(react['src/main.jsx'], contains('createRoot'));

    final vue = filesOf('vue');
    expect(vue['index.html'], contains('/src/main.js'));
    expect(vue['src/main.js'], contains('createApp'));

    final next = filesOf('nextjs');
    expect(next['app/layout.jsx'], contains('<html'));
    expect(next['app/layout.jsx'], contains('{children}'));
    expect(next['app/page.jsx'], isNotEmpty);

    final svelte = filesOf('sveltekit');
    expect(svelte['src/app.html'], contains('%sveltekit.body%'));
    expect(svelte['src/app.html'], contains('%sveltekit.head%'));

    final astro = filesOf('astro');
    expect(astro['src/pages/index.astro'], isNotEmpty);
    expect(astro['astro.config.mjs'], contains('astro'));

    final nuxt = filesOf('nuxt');
    expect(nuxt['app.vue'], contains('<template>'));
    expect(nuxt['nuxt.config.js'], contains('defineNuxtConfig'));

    final angular = filesOf('angular');
    expect(angular['src/main.ts'], contains('bootstrapApplication'));
    expect(angular['src/index.html'], contains('<app-root>'));
    expect(jsonDecode(angular['angular.json']!)['projects'], isNotNull);

    final php = filesOf('php');
    expect(php['index.php'], contains('<?php'));
    expect(php['index.php'], contains('htmlspecialchars'));

    final flask = filesOf('flask');
    expect(flask['app.py'], contains('Flask('));
    expect(flask['app.py'], contains('@app.route'));
    expect(flask['app.py'], contains('render_template_string'));
  });
}
