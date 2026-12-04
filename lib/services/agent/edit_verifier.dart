/// CubicLM Agentic Workspace — post-edit syntax verification.
///
/// After the agent writes or edits files, [EditVerifier] runs a cheap
/// language-specific syntax check (node --check, python ast.parse, php -l,
/// JSON parse) and returns a compact report. [AgentLoop] feeds that report
/// back to the model so it can fix its own mistakes before answering.
///
/// The shell runner is injected so the verifier is unit-testable without a
/// sandbox. Missing runtimes are treated as "not checkable" and stay silent —
/// an Android install without the Node bundle must not look like a JS error.
library;

import 'dart:convert';
import 'dart:io';

/// Result of one verification command.
class VerifyRunResult {
  final String stdout;
  final String stderr;
  final int exitCode;
  final bool timedOut;

  const VerifyRunResult({
    this.stdout = '',
    this.stderr = '',
    this.exitCode = -1,
    this.timedOut = false,
  });

  bool get success => !timedOut && exitCode == 0;

  String get combined =>
      [stdout, stderr].where((s) => s.trim().isNotEmpty).join('\n');
}

/// Runs one command in [workDir]. Injected by the runner (sandbox/host).
typedef VerifyRunner = Future<VerifyRunResult> Function(
  String command, {
  required String workDir,
  required Duration timeout,
});

/// One verification report. Null from [EditVerifier.verify] means clean or
/// nothing checkable.
class EditCheckFinding {
  final String output;
  const EditCheckFinding(this.output);
}

/// Cheap syntax checker for the languages the bundled runtimes cover.
class EditVerifier {
  final VerifyRunner run;

  /// How many changed files to check per agent turn.
  final int maxFiles;

  /// Files above this size are skipped (generated/minified bundles).
  final int maxFileBytes;

  /// Per-command timeout. Syntax checks are expected to be quick.
  final Duration timeout;

  const EditVerifier({
    required this.run,
    this.maxFiles = 4,
    this.maxFileBytes = 256 * 1024,
    this.timeout = const Duration(seconds: 12),
  });

  /// Check [paths] (project-relative) inside [workDir].
  /// Returns null when every checked file parses or nothing was checkable.
  Future<EditCheckFinding?> verify(
    List<String> paths,
    String workDir,
  ) async {
    if (workDir.isEmpty || paths.isEmpty) return null;
    final seen = <String>{};
    final findings = <String>[];
    var checked = 0;

    for (final raw in paths) {
      if (checked >= maxFiles) break;
      final path = raw.trim().replaceAll('\\', '/');
      if (path.isEmpty || !seen.add(path)) continue;
      if (path.startsWith('/') || path.contains('..')) continue;

      final file = File('$workDir/$path');
      try {
        if (!await file.exists()) continue;
        if (await file.length() > maxFileBytes) continue;
      } catch (_) {
        continue;
      }

      final ext = _extension(path);
      if (ext == 'json') {
        if (await _checkJson(file, path, findings)) checked++;
        continue;
      }

      final command = _commandFor(ext, path);
      if (command == null) continue;
      checked++;

      VerifyRunResult result;
      try {
        result = await run(command, workDir: workDir, timeout: timeout);
      } catch (_) {
        continue;
      }

      // python3 is not always present (Windows ships `python`); retry once.
      if (ext == 'py' && _missingTool(result)) {
        try {
          result = await run(_pythonCommand(path, 'python'),
              workDir: workDir, timeout: timeout);
        } catch (_) {
          continue;
        }
      }

      if (result.success || _missingTool(result)) continue;
      final detail = _detail(result);
      if (detail.isEmpty) continue;
      findings.add('- $path:\n$detail');
    }

    if (findings.isEmpty) return null;
    final text = findings.join('\n');
    return EditCheckFinding(
      text.length > 4000 ? '${text.substring(0, 4000)}…' : text,
    );
  }

  // ── Language mapping ─────────────────────────────────────────────

  static String _extension(String path) {
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }

  static String? _commandFor(String ext, String path) {
    final q = _quote(path);
    switch (ext) {
      case 'js':
      case 'mjs':
      case 'cjs':
        return 'node --check $q';
      case 'py':
        return _pythonCommand(path, 'python3');
      case 'php':
        return 'php -l $q';
      default:
        return null;
    }
  }

  /// `ast.parse` never writes `__pycache__`, unlike `py_compile`.
  static String _pythonCommand(String path, String exe) {
    final q = _quote(path);
    return '$exe -c "import ast,sys;'
        "ast.parse(open(sys.argv[1],encoding='utf-8',errors='replace').read())"
        '" $q';
  }

  static String _quote(String value) =>
      '"${value.replaceAll('"', r'\"')}"';

  // ── JSON (pure Dart, no runtime) ─────────────────────────────────

  static Future<bool> _checkJson(
    File file,
    String path,
    List<String> findings,
  ) async {
    String text;
    try {
      text = await file.readAsString();
    } catch (_) {
      return false;
    }
    // tsconfig/jsconfig and other JSONC files legitimately carry comments.
    if (path.endsWith('tsconfig.json') ||
        path.endsWith('jsconfig.json') ||
        text.contains('//') ||
        text.contains('/*')) {
      return false;
    }
    try {
      jsonDecode(text);
    } on FormatException catch (e) {
      findings.add(
        '- $path:\ninvalid JSON: ${e.message}'
        '${e.offset == null ? '' : ' (offset ${e.offset})'}',
      );
      return true;
    }
    return true;
  }

  // ── Result shaping ───────────────────────────────────────────────

  static bool _missingTool(VerifyRunResult result) {
    if (result.exitCode == 127 || result.exitCode == 9009) return true;
    final text = result.combined.toLowerCase();
    return text.contains('command not found') ||
        text.contains('is not recognized as an internal or external command') ||
        text.contains('no such file or directory');
  }

  static String _detail(VerifyRunResult result) {
    var text = result.combined.trim();
    if (result.timedOut) {
      text = '${text.isEmpty ? '' : '$text\n'}(timed out)';
    }
    if (text.isEmpty) text = '(no output)';
    if (text.length > 1200) text = '${text.substring(0, 1200)}…';
    return text
        .split('\n')
        .map((l) => '  $l')
        .join('\n');
  }
}
