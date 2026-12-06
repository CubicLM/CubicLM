import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/cubicapp/cubicapp_project_store.dart';
import 'package:cubiclm/services/cubicapp/cubicapp_templates.dart';

void main() {
  late Directory tempDir;
  late CubicAppProjectStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('cubicapp_store_test');
    store = CubicAppProjectStore(rootOverride: tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  CubicAppProject makeProject(String id, String name) {
    final template = cubicAppTemplates().firstWhere((t) => t.id == 'notes');
    return CubicAppProject(
      id: id,
      name: name,
      appId: cubicAppIdForName(name),
      templateId: template.id,
      updatedAt: DateTime.now(),
      files: buildCubicAppProject(
          template: template, appId: cubicAppIdForName(name), appName: name),
    );
  }

  test('save → list → reopen keeps every source file', () async {
    final project = makeProject('app_1', 'Notes App');
    await store.save(project);

    final projects = await store.listProjects();
    expect(projects.length, 1);
    final loaded = projects.single;
    expect(loaded.name, 'Notes App');
    expect(loaded.appId, 'com.cubicapp.notesapp');
    expect(loaded.templateId, 'notes');
    expect(loaded.fileCount, project.fileCount);
    expect(loaded.mainActivityPath, isNotNull);
    expect(loaded.files[loaded.mainActivityPath], contains('NotesAdapter'));
  });

  test('edits persist and newest project sorts first', () async {
    final older = makeProject('app_1', 'First App');
    await store.save(older);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final newer = makeProject('app_2', 'Second App');
    await store.save(newer);

    newer.files['README.md'] = '# Second App\n\nedited';
    await store.save(newer);

    final projects = await store.listProjects();
    expect(projects.map((p) => p.id).toList(), ['app_2', 'app_1']);
    expect(projects.first.files['README.md'], contains('edited'));
  });

  test('delete removes only that project', () async {
    await store.save(makeProject('app_1', 'First App'));
    await store.save(makeProject('app_2', 'Second App'));
    await store.delete('app_1');
    final projects = await store.listProjects();
    expect(projects.length, 1);
    expect(projects.single.id, 'app_2');
  });

  test('a corrupt project file never hides the valid ones', () async {
    await store.save(makeProject('app_1', 'Good App'));
    await File('${tempDir.path}/broken.json').writeAsString('{not json');
    final projects = await store.listProjects();
    expect(projects.length, 1);
    expect(projects.single.name, 'Good App');
  });
}
