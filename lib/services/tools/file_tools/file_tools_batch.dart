part of '../file_tools.dart';

/// Apply atomic batch find-and-replace edits across multiple files.
class BatchEditFilesTool extends Tool {
  @override
  String get name => 'batch_edit_files';

  @override
  String get description =>
      'Perform atomic find-and-replace edits across multiple files. If any single edit fails, all changes are rolled back.';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': {
          'edits': {
            'type': 'array',
            'description': 'List of edit operations',
            'items': {
              'type': 'object',
              'properties': {
                'path': {'type': 'string'},
                'old_text': {'type': 'string'},
                'new_text': {'type': 'string'},
              },
              'required': ['path', 'old_text', 'new_text'],
            },
          },
        },
        'required': ['edits'],
      };

  @override
  ToolRisk get risk => ToolRisk.review;

  @override
  Future<ToolResult> execute(Map<String, dynamic> args, ToolContext context) async {
    final rawEdits = args['edits'];
    if (rawEdits is! List || rawEdits.isEmpty) {
      return ToolResult.error('A non-empty list of edits is required.');
    }

    final pending = <({File file, String path, String original, String content})>[];
    final modifiedPaths = <String>[];

    for (final raw in rawEdits) {
      if (raw is! Map) continue;
      final path = raw['path'] as String? ?? '';
      final oldText = raw['old_text'] as String? ?? '';
      final newText = raw['new_text'] as String? ?? '';

      final safePath = _safePath(path, context.workspacePath);
      if (safePath == null) {
        return ToolResult.error('Invalid path "$path" (traversal not allowed).');
      }

      final file = File(safePath);
      if (!await file.exists()) {
        return ToolResult.error('File not found for batch edit: $path');
      }

      final content = await file.readAsString();
      if (!content.contains(oldText)) {
        return ToolResult.error(
          'old_text not found in $path. Batch edit aborted; no files were modified.',
        );
      }

      final updated = content.replaceFirst(oldText, newText);
      pending.add((file: file, path: path, original: content, content: updated));
      modifiedPaths.add(path);
    }

    if (pending.isEmpty) {
      return ToolResult.error('No valid edit entries found.');
    }

    final written = <({File file, String original})>[];
    try {
      for (final item in pending) {
        await item.file.writeAsString(item.content);
        written.add((file: item.file, original: item.original));
      }
      final warnings = <String>[
        for (final item in pending)
          if (_validateFileSyntax(item.path, item.content) case final w?) w,
      ];
      final summary =
          'Batch edit completed successfully on ${pending.length} file(s).';
      return ToolResult(
        output: warnings.isEmpty ? summary : '$summary\n${warnings.join('\n')}',
        modifiedFiles: modifiedPaths,
      );
    } catch (e) {
      for (final item in written.reversed) {
        try {
          await item.file.writeAsString(item.original);
        } catch (_) {}
      }
      return ToolResult.error('Failed committing batch edit (rolled back): $e');
    }
  }
}

// ── Syntax Check Helper ─────────────────────────────────────────────

/// Lightweight syntax check that ignores strings and comments so literals
/// or JSX/comments with unmatched delimiters never trigger false positives.
/// Public so [AgentRunnerController] can share the same logic.
String? validateSyntaxLightweight(String path, String content) {
  final ext = path.contains('.') ? path.split('.').last.toLowerCase() : '';
  if (ext == 'json') {
    if (path.endsWith('tsconfig.json') || path.endsWith('jsconfig.json')) {
      return null;
    }
    try {
      jsonDecode(content);
    } catch (e) {
      return 'Syntax Warning: Invalid JSON syntax in $path: $e';
    }
    return null;
  }
  if (!const ['js', 'mjs', 'cjs', 'ts', 'dart', 'java', 'kt', 'cpp', 'c', 'cs']
      .contains(ext)) {
    return null;
  }

  var curly = 0;
  var paren = 0;
  var inSingle = false;
  var inDouble = false;
  var inBacktick = false;
  var inLineComment = false;
  var inBlockComment = false;

  for (var i = 0; i < content.length; i++) {
    final ch = content[i];
    final next = i + 1 < content.length ? content[i + 1] : '';

    if (inLineComment) {
      if (ch == '\n') inLineComment = false;
      continue;
    }
    if (inBlockComment) {
      if (ch == '*' && next == '/') {
        inBlockComment = false;
        i++;
      }
      continue;
    }
    if (inSingle) {
      if (ch == r'\') {
        i++;
      } else if (ch == "'" || ch == '\n') {
        inSingle = false;
      }
      continue;
    }
    if (inDouble) {
      if (ch == r'\') {
        i++;
      } else if (ch == '"' || ch == '\n') {
        inDouble = false;
      }
      continue;
    }
    if (inBacktick) {
      if (ch == r'\') {
        i++;
      } else if (ch == '`') {
        inBacktick = false;
      }
      continue;
    }

    if (ch == '/' && next == '/') {
      inLineComment = true;
      i++;
      continue;
    }
    if (ch == '/' && next == '*') {
      inBlockComment = true;
      i++;
      continue;
    }
    if (ch == "'") {
      inSingle = true;
      continue;
    }
    if (ch == '"') {
      inDouble = true;
      continue;
    }
    if (ch == '`' && (ext == 'js' || ext == 'mjs' || ext == 'cjs' || ext == 'ts')) {
      inBacktick = true;
      continue;
    }

    if (ch == '{') curly++;
    if (ch == '}') curly--;
    if (ch == '(') paren++;
    if (ch == ')') paren--;
  }

  if (curly != 0 || paren != 0) {
    return 'Syntax Warning: Unmatched braces/parentheses in $path (curly: $curly, paren: $paren)';
  }
  return null;
}

String? _validateFileSyntax(String path, String content) =>
    validateSyntaxLightweight(path, content);

// ── Path Safety ──────────────────────────────────────────────────────

const _skipDirSegments = {
  '.checkpoints',
  '.git',
  '.dart_tool',
  '.gradle',
  '.idea',
  '.vs',
  'node_modules',
  'build',
  'dist',
  '.next',
  '.nuxt',
  '__pycache__',
  'target',
  'vendor',
};

bool _isLink(String path) {
  try {
    return FileSystemEntity.isLinkSync(path);
  } catch (_) {
    return true;
  }
}

String _relativePath(String fullPath, String workspacePath) {
  final root = workspacePath
      .replaceAll('\\', '/')
      .replaceAll(RegExp(r'/+$'), '');
  final full = fullPath.replaceAll('\\', '/');
  if (full.startsWith('$root/')) return full.substring(root.length + 1);
  return full.replaceFirst(root, '').replaceFirst(RegExp(r'^/+'), '');
}

bool _shouldSkipPath(String relative) {
  for (final seg in relative.toLowerCase().split('/')) {
    if (_skipDirSegments.contains(seg)) return true;
  }
  return false;
}

/// Validate and resolve a relative path against the workspace.
/// Returns null if the path attempts traversal, escapes via symlink, or is absolute.
String? _safePath(String relativePath, String workspacePath) {
  if (workspacePath.trim().isEmpty) return null; // fail closed
  if (relativePath.startsWith('/') || relativePath.contains(':')) {
    return null; // Absolute path rejected
  }
  if (relativePath.contains('..')) {
    return null; // Traversal rejected
  }
  final sanitized = relativePath.replaceAll('\\', '/');
  final parts = sanitized.split('/').where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return null;

  final rootDir = Directory(workspacePath);
  String resolvedRoot;
  try {
    resolvedRoot = rootDir.existsSync()
        ? rootDir.resolveSymbolicLinksSync()
        : workspacePath;
  } catch (_) {
    return null;
  }
  resolvedRoot =
      resolvedRoot.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '');

  // Reject any existing symlink segment or target escaping the workspace root.
  var cur = resolvedRoot;
  for (var i = 0; i < parts.length; i++) {
    cur = '$cur/${parts[i]}';
    final type = FileSystemEntity.typeSync(cur, followLinks: false);
    if (type == FileSystemEntityType.link) return null;
    if (type == FileSystemEntityType.notFound) break;
    if (i < parts.length - 1 && type != FileSystemEntityType.directory) {
      return null;
    }
  }

  return '$resolvedRoot/${parts.join('/')}';
}

/// Pure whole-identifier rename: replaces every token exactly equal
/// to [oldName] (tokens are maximal `[A-Za-z0-9_$]+` runs, so `foo`
/// never matches inside `foobar` or `xfoo`). Returns the new text
/// and the replacement count. Unit-tested directly.
({String text, int count}) renameIdentifierInText(
    String content, String oldName, String newName) {
  if (oldName.isEmpty || oldName == newName) {
    return (text: content, count: 0);
  }
  final buf = StringBuffer();
  var count = 0;
  var last = 0;
  for (final m in RegExp(r'[A-Za-z0-9_$]+').allMatches(content)) {
    buf.write(content.substring(last, m.start));
    final token = m.group(0)!;
    if (token == oldName) {
      buf.write(newName);
      count++;
    } else {
      buf.write(token);
    }
    last = m.end;
  }
  buf.write(content.substring(last));
  return (text: buf.toString(), count: count);
}

bool _isIdentifier(String s) =>
    RegExp(r'^[A-Za-z_$][A-Za-z0-9_$]*$').hasMatch(s);

