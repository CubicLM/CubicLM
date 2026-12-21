import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:cubiclm/services/agent_workspace.dart';
import 'package:cubiclm/services/workspace/workspace_manager.dart';

class _FakePaths extends PathProviderPlatform {
  final Directory dir;
  _FakePaths(this.dir);

  @override
  Future<String?> getApplicationDocumentsPath() async => dir.path;
}

void main() {
  late Directory tmp;

  setUpAll(() {
    Get.testMode = true;
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('ws_import_test_');
    PathProviderPlatform.instance = _FakePaths(tmp);
    Get.reset();
    Get.put(AgentWorkspaceService());
    Get.put(WorkspaceManager());
  });

  tearDown(() async {
    Get.reset();
    try {
      await tmp.delete(recursive: true);
    } catch (_) {}
  });

  test('importExternalDirectory copies source + binary, skips build/VCS',
      () async {
    final src = Directory('${tmp.path}/external')..createSync(recursive: true);
    File('${src.path}/src/main.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('void main() => print("hi");\n');
    File('${src.path}/assets/logo.bin')
      ..createSync(recursive: true)
      ..writeAsBytesSync([0, 255, 1, 254, 128]);
    File('${src.path}/.env')
      ..createSync(recursive: true)
      ..writeAsStringSync('API_KEY=local\n');
    File('${src.path}/node_modules/dep/index.js')
      ..createSync(recursive: true)
      ..writeAsStringSync('ignored');
    File('${src.path}/packages/app/node_modules/dep/index.js')
      ..createSync(recursive: true)
      ..writeAsStringSync('ignored');
    File('${src.path}/packages/lib/build/out.js')
      ..createSync(recursive: true)
      ..writeAsStringSync('ignored');
    File('${src.path}/.git/config')
      ..createSync(recursive: true)
      ..writeAsStringSync('ignored');

    final wm = Get.find<WorkspaceManager>();
    final ws = Get.find<AgentWorkspaceService>();
    final project = await wm.importExternalDirectory(src.path, 'Imported');
    expect(project, isNotNull);

    final files = await ws.listFiles(project!.id);
    expect(files, contains('src/main.dart'));
    expect(files, contains('assets/logo.bin'));
    // Dotfiles are copied (agent tools can read them by explicit path)
    // but hidden from the file-tree listing; .env is never listed at
    // all — not even with includeHidden — so secrets stay out of
    // listings, AI context and exports.
    expect(files, isNot(contains('.env')));
    expect(files.any((f) => f.startsWith('node_modules/')), isFalse);
    expect(files.any((f) => f.startsWith('packages/app/node_modules/')),
        isFalse);
    expect(files.any((f) => f.startsWith('packages/lib/build/')), isFalse);
    expect(files.any((f) => f.startsWith('.git/')), isFalse);
    expect(await ws.listFiles(project.id, includeHidden: true),
        isNot(contains('.env')));

    expect(await ws.readFile(project.id, 'src/main.dart'),
        'void main() => print("hi");\n');
    expect(await ws.readFile(project.id, '.env'), 'API_KEY=local\n');

    final dir = await ws.dirFor(project.id);
    expect(Directory('${dir.path}/node_modules').existsSync(), isFalse);
    expect(Directory('${dir.path}/.git').existsSync(), isFalse);
    final bytes = await File('${dir.path}/assets/logo.bin').readAsBytes();
    expect(bytes, [0, 255, 1, 254, 128]);
  });
}
