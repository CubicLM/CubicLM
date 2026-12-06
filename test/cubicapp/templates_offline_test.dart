import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/cubicapp/cubicapp_templates.dart';

void main() {
  const appId = 'com.example.demo';
  const pkgPath = 'app/src/main/java/com/example/demo/MainActivity.kt';

  group('CubicApp offline starters', () {
    for (final template in cubicAppTemplates()) {
      test('${template.id} is a complete, buildable Android project', () {
        final files = buildCubicAppProject(
            template: template, appId: appId, appName: 'Demo');

        // Launcher activity with a package that matches the manifest.
        final activity = files[pkgPath];
        expect(activity, isNotNull,
            reason: '${template.id} has no MainActivity.kt');
        expect(activity!.trimLeft().startsWith('package $appId\n'), isTrue,
            reason: 'package must be "$appId", not "$appId.MainActivity"');

        // No unresolved placeholders anywhere.
        for (final entry in files.entries) {
          expect(entry.value.contains('{{PACKAGE}}'), isFalse,
              reason: '${entry.key} still has a placeholder');
        }

        // Manifest + toolchain files are always present.
        final manifest = files['app/src/main/AndroidManifest.xml'];
        expect(manifest, isNotNull);
        expect(manifest, contains('android:name=".MainActivity"'));
        expect(manifest, contains('android:label="Demo"'));
        expect(files['app/build.gradle.kts'],
            contains('applicationId = "$appId"'));
        expect(files['app/build.gradle.kts'],
            contains('androidx.recyclerview:recyclerview'));
        expect(files['settings.gradle.kts'], contains('include(":app")'));

        // Every layout the Kotlin code inflates must exist as a resource.
        final layoutRefs = RegExp(r'R\.layout\.(\w+)')
            .allMatches(activity)
            .map((m) => m.group(1)!)
            .toSet();
        for (final layout in layoutRefs) {
          expect(
              files.containsKey('app/src/main/res/layout/$layout.xml'), isTrue,
              reason: '${template.id} inflates R.layout.$layout but the XML '
                  'is missing — the build would fail');
        }

        // Every view id the Kotlin code looks up must exist in a layout.
        final allLayouts = files.entries
            .where((e) => e.key.startsWith('app/src/main/res/layout/'))
            .map((e) => e.value)
            .join('\n');
        final idRefs = RegExp(r'R\.id\.(\w+)')
            .allMatches(activity)
            .map((m) => m.group(1)!)
            .toSet();
        for (final id in idRefs) {
          expect(allLayouts.contains('@+id/$id'), isTrue,
              reason: '${template.id} uses R.id.$id with no matching @+id');
        }
      });
    }

    test('AI Generate falls back to the blank starter offline', () {
      final template =
          cubicAppTemplates().firstWhere((t) => t.id == 'ai_generate');
      final files = buildCubicAppProject(
          template: template, appId: appId, appName: 'Demo');
      expect(files[pkgPath], contains('AppCompatActivity'));
      expect(files.containsKey('app/src/main/res/layout/activity_main.xml'),
          isTrue);
    });

    test('unknown template ids still produce a launcher activity', () {
      final files = buildCubicAppProject(
        template: const CubicAppTemplate(
            id: 'does_not_exist',
            name: 'Mystery',
            description: '',
            icon: 'file',
            baseFiles: [],
            systemPrompt: ''),
        appId: appId,
        appName: 'Demo',
      );
      expect(files[pkgPath], isNotNull);
    });
  });

  group('parseAiGeneratedFiles', () {
    test('strict JSON', () {
      final files = parseAiGeneratedFiles(
          '{"files":[{"path":"app/src/main/java/com/a/MainActivity.kt","content":"package com.a\\nclass MainActivity"}]}');
      expect(files.length, 1);
      expect(files.values.single, 'package com.a\nclass MainActivity');
    });

    test('JSON inside markdown fences', () {
      final files = parseAiGeneratedFiles(
          'Here you go:\n```json\n{"files":[{"path":"a.kt","content":"code"}]}\n```');
      expect(files['a.kt'], 'code');
    });

    test('lenient JSON survives raw newlines and unescaped quotes', () {
      const raw = '{"files":[{"path":"Main.kt","content":"package com.a\n'
          'class Main { fun x() { println("hi") } }\n"}]}';
      final files = parseAiGeneratedFiles(raw);
      expect(files['Main.kt'], contains('println("hi")'));
      expect(files['Main.kt'], contains('package com.a'));
    });

    test('markdown fence with a path comment', () {
      final files = parseAiGeneratedFiles(
          '```kotlin\n// app/src/main/java/com/a/MainActivity.kt\npackage com.a\nclass MainActivity\n```');
      expect(files['app/src/main/java/com/a/MainActivity.kt'],
          contains('class MainActivity'));
    });

    test('bare Kotlin response uses the declared package for the path', () {
      final files = parseAiGeneratedFiles(
          'package com.acme.shop\n\nclass MainActivity {}');
      expect(
          files.keys.single, 'app/src/main/java/com/acme/shop/MainActivity.kt');
    });

    test('path traversal and empty files are dropped', () {
      final files = parseAiGeneratedFiles(
          '{"files":[{"path":"../evil.kt","content":"x"},{"path":"ok.kt","content":""}]}');
      expect(files, isEmpty);
    });
  });

  group('app identity helpers', () {
    test('slug + applicationId are valid and deterministic', () {
      expect(cubicAppSlug('My Notes App!'), 'mynotesapp');
      expect(cubicAppIdForName('My Notes App!'), 'com.cubicapp.mynotesapp');
      expect(cubicAppSlug('***'), 'app');
    });

    test('prompt becomes a short readable app name', () {
      expect(cubicAppNameFromPrompt('Build an expense tracker app'),
          'Expense tracker app');
      expect(cubicAppNameFromPrompt(''), 'My App');
      expect(cubicAppNameFromPrompt('make a calculator'), 'Calculator');
      expect(cubicAppNameFromPrompt('create').length <= 41, isTrue);
    });
  });
}
