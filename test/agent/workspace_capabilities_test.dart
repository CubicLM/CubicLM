import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/agent/workspace_capabilities.dart';
import 'package:cubiclm/services/tools/file_tools.dart';

void main() {
  group('detectWorkspaceKind', () {
    test('Android gradle project at root', () {
      expect(
        detectWorkspaceKind([
          'settings.gradle.kts',
          'build.gradle.kts',
          'app/build.gradle.kts',
          'app/src/main/AndroidManifest.xml',
          'app/src/main/java/com/example/MainActivity.kt',
        ]),
        WorkspaceKind.android,
      );
    });

    test('Android via app module manifest only', () {
      expect(
        detectWorkspaceKind([
          'app/src/main/AndroidManifest.xml',
          'app/src/main/java/com/example/MainActivity.kt',
        ]),
        WorkspaceKind.android,
      );
    });

    test('Flutter wins over android/web signals', () {
      expect(
        detectWorkspaceKind([
          'pubspec.yaml',
          'android/app/build.gradle.kts',
          'lib/main.dart',
        ]),
        WorkspaceKind.flutter,
      );
    });

    test('Node package.json', () {
      expect(
        detectWorkspaceKind(['package.json', 'src/index.ts', 'index.html']),
        WorkspaceKind.webNode,
      );
    });

    test('Python sources and requirements', () {
      expect(detectWorkspaceKind(['main.py', 'app.py']), WorkspaceKind.python);
      expect(
          detectWorkspaceKind(['requirements.txt', 'src/tool.py']),
          WorkspaceKind.python);
    });

    test('Documents-only workspace', () {
      expect(
        detectWorkspaceKind(['report.pdf', 'data.xlsx', 'notes.docx']),
        WorkspaceKind.documents,
      );
      // HTML present → static web wins (preview is the main action).
      expect(
        detectWorkspaceKind(['index.html', 'manual.pdf']),
        WorkspaceKind.staticWeb,
      );
    });

    test('Static website', () {
      expect(
        detectWorkspaceKind(['index.html', 'styles.css', 'app.js']),
        WorkspaceKind.staticWeb,
      );
    });

    test('Generated trees do not fool detection', () {
      expect(
        detectWorkspaceKind([
          'node_modules/pkg/package.json',
          'build/output/index.html',
        ]),
        WorkspaceKind.blank,
      );
      expect(detectWorkspaceKind(const <String>[]), WorkspaceKind.blank);
    });
  });

  group('workspaceActionsFor', () {
    test('Android gets build_apk action, web does not', () {
      final androidIds =
          workspaceActionsFor(WorkspaceKind.android).map((a) => a.id);
      expect(androidIds, contains('buildApk'));
      final webIds =
          workspaceActionsFor(WorkspaceKind.webNode).map((a) => a.id);
      expect(webIds, isNot(contains('buildApk')));
      expect(webIds, contains('preview'));
    });

    test('every prompt action mentions its tool', () {
      for (final kind in WorkspaceKind.values) {
        for (final a in workspaceActionsFor(kind)) {
          if (a.id == 'buildApk') {
            expect(a.prompt, contains('build_apk'), reason: a.id);
          }
          if (a.id == 'report') {
            expect(a.prompt, contains('make_document'), reason: a.id);
            expect(a.prompt, contains('read_document'), reason: a.id);
          }
          if (a.id == 'verify') {
            expect(a.prompt, contains('verify_project'), reason: a.id);
          }
          if (a.id == 'preview') {
            expect(a.tabIndex, 3, reason: a.id);
          }
        }
      }
    });

    test('capability summary names kind and tools', () {
      final s = workspaceCapabilitySummary(WorkspaceKind.android);
      expect(s, contains('Android app'));
      expect(s, contains('build_apk'));
      expect(s, contains('rename_symbol'));
    });
  });

  group('renameIdentifierInText', () {
    test('whole-word only, counts replacements', () {
      const src = 'final count = 1;\nfinal counter = count + 1;\nprint(count);';
      final r = renameIdentifierInText(src, 'count', 'total');
      expect(r.count, 3);
      expect(r.text, contains('final total = 1;'));
      expect(r.text, contains('final counter = total + 1;'));
      expect(r.text, contains('print(total);'));
    });

    test('no-op when same name or absent', () {
      expect(renameIdentifierInText('abc', 'abc', 'abc').count, 0);
      expect(renameIdentifierInText('abc', 'zzz', 'yyy').count, 0);
      expect(renameIdentifierInText('abc def', 'def', 'xyz').text,
          'abc xyz');
    });

    test('does not match identifier suffixes/prefixes', () {
      final r = renameIdentifierInText('xfoo foox foo', 'foo', 'bar');
      expect(r.count, 1);
      expect(r.text, 'xfoo foox bar');
    });
  });
}
