import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/agent/edit_verifier.dart';

void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('cubiclm_verify_');
  });

  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  EditVerifier verifier(
    Future<VerifyRunResult> Function(String cmd) handler,
  ) {
    return EditVerifier(
      run: (cmd, {required workDir, required timeout}) => handler(cmd),
    );
  }

  File write(String path, String content) {
    final f = File('${tmp.path}/$path');
    f.parent.createSync(recursive: true);
    f.writeAsStringSync(content);
    return f;
  }

  group('EditVerifier — JSON', () {
    test('invalid JSON is reported with its path', () async {
      write('data.json', '{"a": 1,}');
      final finding = await verifier((_) async => const VerifyRunResult())
          .verify(['data.json'], tmp.path);
      expect(finding, isNotNull);
      expect(finding!.output, contains('data.json'));
      expect(finding.output.toLowerCase(), contains('json'));
    });

    test('valid JSON is clean', () async {
      write('data.json', '{"a": 1}');
      final finding = await verifier((_) async => const VerifyRunResult())
          .verify(['data.json'], tmp.path);
      expect(finding, isNull);
    });

    test('JSONC (comments) is skipped instead of flagged', () async {
      write('tsconfig.json', '{"a": 1, // comment\n}');
      final finding = await verifier((_) async => const VerifyRunResult())
          .verify(['tsconfig.json'], tmp.path);
      expect(finding, isNull);
    });
  });

  group('EditVerifier — runtimes', () {
    test('JS syntax error surfaces stderr', () async {
      write('app.js', 'const x = ;');
      final finding = await verifier((cmd) async {
        expect(cmd, contains('node --check'));
        expect(cmd, contains('app.js'));
        return const VerifyRunResult(
            stderr: 'SyntaxError: Unexpected token', exitCode: 1);
      }).verify(['app.js'], tmp.path);
      expect(finding, isNotNull);
      expect(finding!.output, contains('SyntaxError'));
    });

    test('clean JS produces no report', () async {
      write('app.js', 'const x = 1;');
      final finding = await verifier(
        (_) async => const VerifyRunResult(exitCode: 0),
      ).verify(['app.js'], tmp.path);
      expect(finding, isNull);
    });

    test('missing runtime is silently skipped', () async {
      write('app.js', 'const x = ;');
      final finding = await verifier(
        (_) async =>
            const VerifyRunResult(stderr: 'node: command not found', exitCode: 127),
      ).verify(['app.js'], tmp.path);
      expect(finding, isNull);
    });

    test('python3 falls back to python when missing', () async {
      write('app.py', 'def f(:');
      final commands = <String>[];
      final finding = await verifier((cmd) async {
        commands.add(cmd);
        if (cmd.startsWith('python3')) {
          return const VerifyRunResult(
              stderr: 'python3: command not found', exitCode: 127);
        }
        return const VerifyRunResult(exitCode: 0);
      }).verify(['app.py'], tmp.path);
      expect(finding, isNull);
      expect(commands, hasLength(2));
      expect(commands.last, startsWith('python '));
    });

    test('php -l output is reported', () async {
      write('index.php', '<?php echo ;');
      final finding = await verifier((cmd) async {
        expect(cmd, startsWith('php -l'));
        return const VerifyRunResult(
            stderr: 'Parse error: syntax error', exitCode: 255);
      }).verify(['index.php'], tmp.path);
      expect(finding!.output, contains('Parse error'));
    });
  });

  group('EditVerifier — safety limits', () {
    test('traversal and absolute paths are never executed', () async {
      var calls = 0;
      final finding = await verifier((_) async {
        calls++;
        return const VerifyRunResult(exitCode: 1, stderr: 'bad');
      }).verify(['../outside.js', '/etc/passwd'], tmp.path);
      expect(finding, isNull);
      expect(calls, 0);
    });

    test('unknown extensions are ignored', () async {
      write('notes.txt', 'hello');
      var calls = 0;
      final finding = await verifier((_) async {
        calls++;
        return const VerifyRunResult();
      }).verify(['notes.txt'], tmp.path);
      expect(finding, isNull);
      expect(calls, 0);
    });

    test('oversized files are skipped', () async {
      write('big.js', 'x' * (300 * 1024));
      var calls = 0;
      final finding = await verifier((_) async {
        calls++;
        return const VerifyRunResult(exitCode: 1, stderr: 'bad');
      }).verify(['big.js'], tmp.path);
      expect(finding, isNull);
      expect(calls, 0);
    });
  });
}
