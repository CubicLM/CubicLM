import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/tools/file_tools.dart';
import 'package:cubiclm/services/tools/tool_interface.dart';

ToolContext _ctx(String workspace) => ToolContext(
      workspacePath: workspace,
      approve: (_, __) async => true,
    );

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('clm_file_tools_');
  });

  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } catch (_) {}
  });

  group('file tools', () {
    test('write then read round-trips content', () async {
      final ctx = _ctx(tmp.path);
      final written =
          await WriteFileTool().execute({'path': 'a/b.txt', 'content': 'hello'}, ctx);
      expect(written.success, isTrue);
      expect(written.modifiedFiles, contains('a/b.txt'));

      final read = await ReadFileTool().execute({'path': 'a/b.txt'}, ctx);
      expect(read.success, isTrue);
      expect(read.output, 'hello');
    });

    test('read missing file errors', () async {
      final result =
          await ReadFileTool().execute({'path': 'missing.txt'}, _ctx(tmp.path));
      expect(result.success, isFalse);
    });

    test('edit replaces exact text', () async {
      final ctx = _ctx(tmp.path);
      await WriteFileTool()
          .execute({'path': 'e.txt', 'content': 'foo bar foo'}, ctx);
      final edited = await EditFileTool().execute(
          {'path': 'e.txt', 'old_text': 'bar', 'new_text': 'baz'}, ctx);
      expect(edited.success, isTrue);
      final read = await ReadFileTool().execute({'path': 'e.txt'}, ctx);
      expect(read.output, 'foo baz foo');
    });

    test('edit with absent old_text errors', () async {
      final ctx = _ctx(tmp.path);
      await WriteFileTool()
          .execute({'path': 'e2.txt', 'content': 'abc'}, ctx);
      final result = await EditFileTool().execute(
          {'path': 'e2.txt', 'old_text': 'zzz', 'new_text': 'q'}, ctx);
      expect(result.success, isFalse);
    });

    test('list shows files and directory markers', () async {
      final ctx = _ctx(tmp.path);
      await WriteFileTool()
          .execute({'path': 'sub/n.txt', 'content': 'x'}, ctx);
      final result =
          await ListFilesTool().execute({'path': ''}, ctx);
      expect(result.success, isTrue);
      expect(result.output, contains('sub/'));
    });

    test('search finds matching lines with numbers', () async {
      final ctx = _ctx(tmp.path);
      await WriteFileTool().execute(
          {'path': 's.dart', 'content': 'line one\nneedle here\nline three\n'},
          ctx);
      final result = await SearchCodeTool()
          .execute({'pattern': 'needle', 'include': '*.dart'}, ctx);
      expect(result.success, isTrue);
      expect(result.output, contains('s.dart:2:'));
    });

    test('absolute and traversal paths are rejected', () async {
      final ctx = _ctx(tmp.path);
      for (final bad in ['/etc/passwd', '../evil.txt', 'C:\\win.txt']) {
        final r = await ReadFileTool().execute({'path': bad}, ctx);
        expect(r.success, isFalse, reason: bad);
      }
    });

    test('no workspace fails closed instead of using the filesystem root',
        () async {
      final ctx = _ctx('');
      final listed = await ListFilesTool().execute({'path': ''}, ctx);
      expect(listed.success, isFalse);
      final searched =
          await SearchCodeTool().execute({'pattern': 'root'}, ctx);
      expect(searched.success, isFalse);
      final read = await ReadFileTool().execute({'path': 'a.txt'}, ctx);
      expect(read.success, isFalse);
      final write = await WriteFileTool()
          .execute({'path': 'a.txt', 'content': 'x'}, ctx);
      expect(write.success, isFalse);
      expect(File('${tmp.path}/a.txt').existsSync(), isFalse);
    });

    test('read_file supports start_line and end_line and rejects binary files',
        () async {
      final ctx = _ctx(tmp.path);
      await WriteFileTool().execute(
          {'path': 'lines.txt', 'content': 'l1\nl2\nl3\nl4\nl5'}, ctx);
      final slice = await ReadFileTool().execute(
          {'path': 'lines.txt', 'start_line': 2, 'end_line': 4}, ctx);
      expect(slice.success, isTrue);
      expect(slice.output, 'l2\nl3\nl4');

      await File('${tmp.path}/bin.dat').writeAsBytes([1, 2, 0, 4, 5]);
      final bin = await ReadFileTool().execute({'path': 'bin.dat'}, ctx);
      expect(bin.success, isFalse);
      expect(bin.output.toLowerCase(), contains('binary'));
    });

    test('list_files, search_code, and search_symbols skip .checkpoints and node_modules',
        () async {
      final ctx = _ctx(tmp.path);
      await WriteFileTool().execute(
          {'path': 'src/app.dart', 'content': 'class LiveWidget {}'}, ctx);
      await File('${tmp.path}/.checkpoints/123/old.dart').create(recursive: true);
      await File('${tmp.path}/.checkpoints/123/old.dart')
          .writeAsString('class LiveWidget {}');
      await File('${tmp.path}/node_modules/pkg/index.js')
          .create(recursive: true);
      await File('${tmp.path}/node_modules/pkg/index.js')
          .writeAsString('class LiveWidget {}');

      final listed = await ListFilesTool()
          .execute({'path': '', 'recursive': true}, ctx);
      expect(listed.success, isTrue);
      expect(listed.output, contains('src/app.dart'));
      expect(listed.output, isNot(contains('.checkpoints')));
      expect(listed.output, isNot(contains('node_modules')));

      final codeHits =
          await SearchCodeTool().execute({'pattern': 'LiveWidget'}, ctx);
      expect(codeHits.success, isTrue);
      expect(codeHits.output, contains('src/app.dart'));
      expect(codeHits.output, isNot(contains('.checkpoints')));
      expect(codeHits.output, isNot(contains('node_modules')));

      final symHits =
          await SearchSymbolsTool().execute({'symbol': 'LiveWidget'}, ctx);
      expect(symHits.success, isTrue);
      expect(symHits.output, contains('src/app.dart'));
      expect(symHits.output, isNot(contains('.checkpoints')));
    });

    test('validateSyntaxLightweight ignores braces in strings and comments', () {
      expect(
        validateSyntaxLightweight(
          'app.dart',
          'void main() {\n  // {\n  final s = "} (";\n}',
        ),
        isNull,
      );
      expect(
        validateSyntaxLightweight('bad.json', '{oops}'),
        contains('Invalid JSON'),
      );
      expect(
        validateSyntaxLightweight('bad.dart', 'void f() {'),
        contains('Unmatched braces'),
      );
    });
  });
}
