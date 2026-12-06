import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/cubicapp/cubicapp_templates.dart';
import 'package:cubiclm/views/cubicapp/cubicapp_file_tree.dart';

void main() {
  test('file tree is growable (Files tab must not throw)', () {
    final template = cubicAppTemplates().firstWhere((t) => t.id == 'notes');
    final files = buildCubicAppProject(
        template: template, appId: 'com.example.demo', appName: 'Demo');

    // The old const-root implementation threw "Cannot add to an unmodifiable
    // list" right here, which is a grey screen in release builds.
    final root = buildCubicAppFileTree(files.keys);

    expect(root.children, isNotEmpty);
    expect(root.children.first.isDir, isTrue,
        reason: 'directories sort before files');

    final app = root.children.firstWhere((n) => n.name == 'app');
    final main = app.children
        .firstWhere((n) => n.name == 'src')
        .children
        .firstWhere((n) => n.name == 'main');
    final names = main.children.map((n) => n.name).toList();
    expect(names, containsAll(['java', 'res', 'AndroidManifest.xml']));
    expect(names.first, isNot('AndroidManifest.xml'),
        reason: 'folders come before the manifest file');

    // Adding another file later (AI edit) must keep working on the same tree.
    final again = buildCubicAppFileTree(
        [...files.keys, 'app/src/main/res/layout/item_extra.xml']);
    expect(again.children, isNotEmpty);
  });

  test('deep paths nest and duplicate segments are reused', () {
    final root = buildCubicAppFileTree([
      'app/src/main/java/com/a/MainActivity.kt',
      'app/src/main/java/com/a/Second.kt',
      'app/src/main/res/layout/activity_main.xml',
    ]);
    final main = root.children.single // app
        .children.single // src
        .children.single; // main
    // main has both java/ and res/ — pick the package branch explicitly.
    expect(main.children.map((n) => n.name).toList(), ['java', 'res']);
    final java = main.children.first; // java package root
    final com = java.children.single; // com
    expect(com.name, 'com');
    final a = com.children.single;
    expect(a.children.map((n) => n.name).toList(),
        ['MainActivity.kt', 'Second.kt']);
    expect(a.children.every((n) => !n.isDir), isTrue);
  });

  test('empty input produces an empty, still growable root', () {
    final root = buildCubicAppFileTree(const []);
    expect(root.children, isEmpty);
    root.children.add(CubicAppFileNode(name: 'a', path: 'a', isDir: false));
    expect(root.children.length, 1);
  });
}
