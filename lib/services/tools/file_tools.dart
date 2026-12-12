/// CubicLM Agentic Tool System — built-in file operation tools.
///
/// Provides read_file, write_file, edit_file, list_files, and search_code.
/// All paths are relative to the workspace and validated for safety.
library;

import 'dart:convert';
import 'dart:io';

import 'tool_interface.dart';

/// Read a file's content.
class ReadFileTool extends Tool {
  @override
  String get name => 'read_file';

  @override
  String get description =>
      'Read the content of a text file (optionally by 1-based line range).';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': {
          'path': {
            'type': 'string',
            'description': 'Relative path to the file (e.g. "src/main.dart")',
          },
          'start_line': {
            'type': 'integer',
            'description': 'Optional 1-based start line (inclusive).',
          },
          'end_line': {
            'type': 'integer',
            'description': 'Optional 1-based end line (inclusive).',
          },
        },
        'required': ['path'],
      };

  @override
  ToolRisk get risk => ToolRisk.safe;

  @override
  Future<ToolResult> execute(Map<String, dynamic> args, ToolContext context) async {
    final path = args['path'] as String? ?? '';
    if (path.isEmpty) return ToolResult.error('Path is required.');

    final safePath = _safePath(path, context.workspacePath);
    if (safePath == null) return ToolResult.error('Invalid path (traversal not allowed).');

    final file = File(safePath);
    if (!await file.exists()) return ToolResult.error('File not found: $path');

    try {
      final bytes = await file.readAsBytes();
      final probeLen = bytes.length < 8192 ? bytes.length : 8192;
      for (var i = 0; i < probeLen; i++) {
        if (bytes[i] == 0) {
          return ToolResult.error(
              'Binary file ($path, ${bytes.length} bytes) cannot be read as text.');
        }
      }
      final content = utf8.decode(bytes);
      final startLine = (args['start_line'] as num?)?.toInt();
      final endLine = (args['end_line'] as num?)?.toInt();
      if (startLine != null || endLine != null) {
        final lines = content.split('\n');
        final from = ((startLine ?? 1) - 1).clamp(0, lines.length);
        final to = (endLine ?? lines.length).clamp(from, lines.length);
        final slice = lines.sublist(from, to).join('\n');
        if (slice.length > 50000) {
          return ToolResult.truncated(slice.substring(0, 50000));
        }
        return ToolResult(output: slice);
      }
      if (content.length > 50000) {
        return ToolResult.truncated(
          content.substring(0, 50000),
        );
      }
      return ToolResult(output: content);
    } on FormatException {
      return ToolResult.error('File "$path" is not valid UTF-8 text.');
    } catch (e) {
      return ToolResult.error('Failed to read file: $e');
    }
  }
}

/// Write content to a file (create or overwrite).
class WriteFileTool extends Tool {
  @override
  String get name => 'write_file';

  @override
  String get description =>
      'Write content to a file. Creates the file if it doesn\'t exist, overwrites if it does. Creates parent directories automatically.';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': {
          'path': {
            'type': 'string',
            'description': 'Relative path to the file (e.g. "src/main.dart")',
          },
          'content': {
            'type': 'string',
            'description': 'The content to write to the file',
          },
        },
        'required': ['path', 'content'],
      };

  @override
  ToolRisk get risk => ToolRisk.review;

  @override
  Future<ToolResult> execute(Map<String, dynamic> args, ToolContext context) async {
    final path = args['path'] as String? ?? '';
    final content = args['content'] as String? ?? '';
    if (path.isEmpty) return ToolResult.error('Path is required.');

    final safePath = _safePath(path, context.workspacePath);
    if (safePath == null) return ToolResult.error('Invalid path (traversal not allowed).');

    try {
      final file = File(safePath);
      await file.parent.create(recursive: true);
      await file.writeAsString(content);
      final syntaxWarn = _validateFileSyntax(path, content);
      final outMsg = syntaxWarn != null
          ? 'File written: $path (${content.length} chars)\n$syntaxWarn'
          : 'File written: $path (${content.length} chars)';
      return ToolResult(
        output: outMsg,
        modifiedFiles: [path],
      );
    } catch (e) {
      return ToolResult.error('Failed to write file: $e');
    }
  }
}

/// Find-and-replace edit in a file.
class EditFileTool extends Tool {
  @override
  String get name => 'edit_file';

  @override
  String get description =>
      'Replace exact text in a file. The old_text must match exactly (including whitespace and indentation).';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': {
          'path': {
            'type': 'string',
            'description': 'Relative path to the file',
          },
          'old_text': {
            'type': 'string',
            'description': 'The exact text to find and replace',
          },
          'new_text': {
            'type': 'string',
            'description': 'The replacement text',
          },
        },
        'required': ['path', 'old_text', 'new_text'],
      };

  @override
  ToolRisk get risk => ToolRisk.review;

  @override
  Future<ToolResult> execute(Map<String, dynamic> args, ToolContext context) async {
    final path = args['path'] as String? ?? '';
    final oldText = args['old_text'] as String? ?? '';
    final newText = args['new_text'] as String? ?? '';
    if (path.isEmpty) return ToolResult.error('Path is required.');
    if (oldText.isEmpty) return ToolResult.error('old_text is required.');

    final safePath = _safePath(path, context.workspacePath);
    if (safePath == null) return ToolResult.error('Invalid path (traversal not allowed).');

    final file = File(safePath);
    if (!await file.exists()) return ToolResult.error('File not found: $path');

    try {
      var content = await file.readAsString();
      if (!content.contains(oldText)) {
        return ToolResult.error('old_text not found in $path');
      }
      content = content.replaceFirst(oldText, newText);
      await file.writeAsString(content);
      final syntaxWarn = _validateFileSyntax(path, content);
      final outMsg = syntaxWarn != null
          ? 'File edited: $path\n$syntaxWarn'
          : 'File edited: $path';
      return ToolResult(
        output: outMsg,
        modifiedFiles: [path],
      );
    } catch (e) {
      return ToolResult.error('Failed to edit file: $e');
    }
  }
}

/// List files in a directory.
class ListFilesTool extends Tool {
  @override
  String get name => 'list_files';

  @override
  String get description =>
      'List files and directories at a path. Returns names with / for directories.';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': {
          'path': {
            'type': 'string',
            'description':
                'Relative directory path (e.g. "src" or "" for root). Defaults to workspace root.',
          },
          'recursive': {
            'type': 'boolean',
            'description': 'If true, list all files recursively. Default: false.',
          },
        },
      };

  @override
  ToolRisk get risk => ToolRisk.safe;

  @override
  Future<ToolResult> execute(Map<String, dynamic> args, ToolContext context) async {
    final relPath = (args['path'] as String? ?? '').trim();
    final recursive = args['recursive'] as bool? ?? false;

    if (context.workspacePath.trim().isEmpty) {
      return ToolResult.error('No workspace is open.');
    }

    final dirPath = relPath.isEmpty
        ? context.workspacePath
        : _safePath(relPath, context.workspacePath);
    if (dirPath == null) return ToolResult.error('Invalid path.');

    final dir = Directory(dirPath);
    if (!await dir.exists()) return ToolResult.error('Directory not found: $relPath');

    final entries = <String>[];
    var capped = false;
    const maxEntries = 500;
    try {
      if (recursive) {
        await for (final entity in dir.list(recursive: true, followLinks: false)) {
          if (_isLink(entity.path)) continue;
          final relative = _relativePath(entity.path, context.workspacePath);
          if (_shouldSkipPath(relative)) continue;
          if (entries.length >= maxEntries) {
            capped = true;
            break;
          }
          if (entity is Directory) {
            entries.add('$relative/');
          } else {
            entries.add(relative);
          }
        }
      } else {
        await for (final entity in dir.list(followLinks: false)) {
          if (_isLink(entity.path)) continue;
          final name = entity.path.split(Platform.pathSeparator).last;
          if (_skipDirSegments.contains(name.toLowerCase())) continue;
          if (entries.length >= maxEntries) {
            capped = true;
            break;
          }
          if (entity is Directory) {
            entries.add('$name/');
          } else {
            entries.add(name);
          }
        }
      }
    } catch (e) {
      return ToolResult.error('Failed to list directory: $e');
    }

    if (entries.isEmpty) return const ToolResult(output: '(empty directory)');
    entries.sort();
    return ToolResult(output: entries.join('\n'), truncated: capped);
  }
}

/// Search for a pattern across files (grep-like).
class SearchCodeTool extends Tool {
  @override
  String get name => 'search_code';

  @override
  String get description =>
      'Search for a text pattern across files in the workspace. Returns matching lines with file paths and line numbers.';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': {
          'pattern': {
            'type': 'string',
            'description': 'Text pattern to search for (case-insensitive)',
          },
          'path': {
            'type': 'string',
            'description':
                'Relative directory to search in. Defaults to entire workspace.',
          },
          'include': {
            'type': 'string',
            'description':
                'File pattern to include (e.g. "*.dart", "*.js"). Default: all files.',
          },
        },
        'required': ['pattern'],
      };

  @override
  ToolRisk get risk => ToolRisk.safe;

  @override
  Future<ToolResult> execute(Map<String, dynamic> args, ToolContext context) async {
    final pattern = args['pattern'] as String? ?? '';
    final relPath = (args['path'] as String? ?? '').trim();
    final include = args['include'] as String? ?? '';

    if (pattern.isEmpty) return ToolResult.error('Pattern is required.');
    if (context.workspacePath.trim().isEmpty) {
      return ToolResult.error('No workspace is open.');
    }

    final searchDir = relPath.isEmpty
        ? context.workspacePath
        : _safePath(relPath, context.workspacePath);
    if (searchDir == null) return ToolResult.error('Invalid path.');

    final dir = Directory(searchDir);
    if (!await dir.exists()) return ToolResult.error('Directory not found: $relPath');

    final regex = RegExp(pattern, caseSensitive: false);
    final includeGlob = include.isNotEmpty
        ? RegExp(include.replaceAll('*', '.*'), caseSensitive: false)
        : null;

    final results = <String>[];
    try {
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is! File || _isLink(entity.path)) continue;
        final relative = _relativePath(entity.path, context.workspacePath);
        if (_shouldSkipPath(relative)) continue;
        if (includeGlob != null &&
            !includeGlob.hasMatch(entity.path.split(Platform.pathSeparator).last)) {
          continue;
        }

        try {
          final lines = await entity.readAsLines();
          for (var i = 0; i < lines.length; i++) {
            if (regex.hasMatch(lines[i])) {
              results.add('$relative:${i + 1}: ${lines[i].trim()}');
              if (results.length >= 50) break;
            }
          }
          if (results.length >= 50) break;
        } catch (_) {
          // Skip binary files or unreadable files
        }
      }
    } catch (e) {
      return ToolResult.error('Search failed: $e');
    }

    if (results.isEmpty) return const ToolResult(output: 'No matches found.');
    final truncated = results.length >= 50;
    return ToolResult(
      output: results.join('\n'),
      truncated: truncated,
    );
  }
}

/// Search for code symbols (classes, functions, methods, variables).
class SearchSymbolsTool extends Tool {
  @override
  String get name => 'search_symbols';

  @override
  String get description =>
      'Search for class, function, interface, or variable symbol declarations across the workspace.';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': {
          'symbol': {
            'type': 'string',
            'description': 'Name or fragment of class, function, or symbol to search for',
          },
        },
        'required': ['symbol'],
      };

  @override
  ToolRisk get risk => ToolRisk.safe;

  @override
  Future<ToolResult> execute(Map<String, dynamic> args, ToolContext context) async {
    final symbol = (args['symbol'] as String? ?? '').trim();
    if (symbol.isEmpty) return ToolResult.error('Symbol name is required.');
    if (context.workspacePath.trim().isEmpty) return ToolResult.error('No workspace is open.');

    final dir = Directory(context.workspacePath);
    if (!await dir.exists()) return ToolResult.error('Workspace directory not found.');

    final declRegex = RegExp(
      r'^\s*(class|interface|function|def|const|var|let|enum|struct|trait|type)\s+([A-Za-z0-9_$]+)',
      caseSensitive: false,
    );

    final results = <String>[];
    var capped = false;
    try {
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is! File || _isLink(entity.path)) continue;
        final relative = _relativePath(entity.path, context.workspacePath);
        if (_shouldSkipPath(relative)) continue;
        try {
          final lines = await entity.readAsLines();
          for (var i = 0; i < lines.length; i++) {
            final line = lines[i];
            final match = declRegex.firstMatch(line);
            if (match != null) {
              final name = match.group(2) ?? '';
              if (name.toLowerCase().contains(symbol.toLowerCase())) {
                results.add('$relative:${i + 1}: ${line.trim()}');
                if (results.length >= 100) {
                  capped = true;
                  break;
                }
              }
            }
          }
          if (capped) break;
        } catch (_) {}
      }
    } catch (e) {
      return ToolResult.error('Symbol search failed: $e');
    }

    if (results.isEmpty) return ToolResult(output: 'No symbols matching "$symbol" found.');
    return ToolResult(output: results.join('\n'), truncated: capped);
  }
}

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

/// Workspace-wide whole-identifier rename (refactor tool).
class RenameSymbolTool extends Tool {
  @override
  String get name => 'rename_symbol';

  @override
  String get description =>
      'Rename a symbol/identifier across the workspace (or a path '
      'scope): whole-word replacement only, so "count" never matches '
      'inside "counter". Reports per-file replacement counts. Use for '
      'renames/refactors instead of editing files one by one.';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': {
          'old_name': {
            'type': 'string',
            'description': 'Exact identifier to rename (e.g. "CounterScreen")',
          },
          'new_name': {
            'type': 'string',
            'description': 'Replacement identifier',
          },
          'path': {
            'type': 'string',
            'description':
                'Optional file or directory scope (default: whole workspace)',
          },
          'extensions': {
            'type': 'array',
            'items': {'type': 'string'},
            'description':
                'Optional extension filter, e.g. [".dart", ".kt", ".ts"]',
          },
        },
        'required': ['old_name', 'new_name'],
      };

  @override
  ToolRisk get risk => ToolRisk.review;

  @override
  Future<ToolResult> execute(Map<String, dynamic> args, ToolContext context) async {
    final oldName = (args['old_name'] as String? ?? '').trim();
    final newName = (args['new_name'] as String? ?? '').trim();
    if (!_isIdentifier(oldName)) {
      return ToolResult.error('old_name must be a valid identifier: "$oldName"');
    }
    if (!_isIdentifier(newName)) {
      return ToolResult.error('new_name must be a valid identifier: "$newName"');
    }
    if (oldName == newName) {
      return ToolResult.error('old_name and new_name are identical.');
    }
    final root = context.workspacePath;
    final scopeRaw = (args['path'] as String? ?? '').trim();
    Directory scopeDir;
    File? singleFile;
    if (scopeRaw.isEmpty || scopeRaw == '.') {
      scopeDir = Directory(root);
    } else {
      final safe = _safePath(scopeRaw, root);
      if (safe == null) {
        return ToolResult.error('Invalid path (traversal not allowed): $scopeRaw');
      }
      final type = FileSystemEntity.typeSync(safe, followLinks: false);
      if (type == FileSystemEntityType.file) {
        singleFile = File(safe);
        scopeDir = Directory(root);
      } else if (type == FileSystemEntityType.directory) {
        scopeDir = Directory(safe);
      } else {
        return ToolResult.error('Path not found: $scopeRaw');
      }
    }
    final exts = (args['extensions'] as List?)
        ?.map((e) => e.toString().toLowerCase())
        .toSet();
    final candidates = <File>[];
    if (singleFile != null) {
      candidates.add(singleFile);
    } else {
      try {
        await for (final e in scopeDir.list(
            recursive: true, followLinks: false)) {
          if (e is File) candidates.add(e);
        }
      } catch (err) {
        return ToolResult.error('Failed to scan workspace: $err');
      }
    }
    final changed = <String>[];
    final lines = <String>[];
    var total = 0;
    for (final f in candidates) {
      if (changed.length >= 300) break;
      final rel = _relativePath(f.path, root);
      if (_shouldSkipPath(rel)) continue;
      if (exts != null && exts.isNotEmpty) {
        final lower = rel.toLowerCase();
        final dot = lower.lastIndexOf('.');
        final ext = dot >= 0 ? lower.substring(dot) : '';
        if (!exts.contains(ext)) continue;
      }
      try {
        final bytes = await f.readAsBytes();
        if (bytes.length > 1024 * 1024) continue;
        final probe = bytes.length < 8192 ? bytes.length : 8192;
        var binary = false;
        for (var i = 0; i < probe; i++) {
          if (bytes[i] == 0) binary = true;
        }
        if (binary) continue;
        final content = utf8.decode(bytes);
        final renamed = renameIdentifierInText(content, oldName, newName);
        if (renamed.count == 0) continue;
        await f.writeAsString(renamed.text);
        changed.add(rel);
        lines.add('$rel ×${renamed.count}');
        total += renamed.count;
      } catch (_) {
        continue;
      }
    }
    if (changed.isEmpty) {
      return ToolResult(
          output:
              'No occurrences of "$oldName" found${scopeRaw.isEmpty ? '' : ' under $scopeRaw'}. Nothing changed.');
    }
    return ToolResult(
      output:
          'Renamed $oldName → $newName: $total replacement(s) in ${changed.length} file(s).\n${lines.take(40).join('\n')}${lines.length > 40 ? '\n…(${lines.length - 40} more files)' : ''}',
      modifiedFiles: changed,
    );
  }
}

/// Move/rename a file or directory inside the jail.
class MoveFileTool extends Tool {
  @override
  String get name => 'move_file';

  @override
  String get description =>
      'Move or rename a file/directory within the workspace. Creates '
      'destination parent folders. Fails if the destination exists '
      'unless overwrite=true.';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': {
          'from': {
            'type': 'string',
            'description': 'Current relative path',
          },
          'to': {
            'type': 'string',
            'description': 'New relative path',
          },
          'overwrite': {
            'type': 'boolean',
            'description': 'Replace destination if it exists (default false)',
          },
        },
        'required': ['from', 'to'],
      };

  @override
  ToolRisk get risk => ToolRisk.review;

  @override
  Future<ToolResult> execute(Map<String, dynamic> args, ToolContext context) async {
    final from = (args['from'] as String? ?? '').trim();
    final to = (args['to'] as String? ?? '').trim();
    if (from.isEmpty || to.isEmpty) {
      return ToolResult.error('Both "from" and "to" are required.');
    }
    final src = _safePath(from, context.workspacePath);
    final dst = _safePath(to, context.workspacePath);
    if (src == null || dst == null) {
      return ToolResult.error('Invalid path (traversal not allowed).');
    }
    if (src == dst) return ToolResult.error('Source and destination are the same.');
    final type = FileSystemEntity.typeSync(src, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      return ToolResult.error('Source not found: $from');
    }
    final overwrite = args['overwrite'] == true;
    final dstType = FileSystemEntity.typeSync(dst, followLinks: false);
    if (dstType != FileSystemEntityType.notFound && !overwrite) {
      return ToolResult.error(
          'Destination already exists: $to (pass overwrite=true to replace).');
    }
    try {
      await Directory(dst).parent.create(recursive: true);
      if (overwrite && dstType != FileSystemEntityType.notFound) {
        if (dstType == FileSystemEntityType.directory) {
          await Directory(dst).delete(recursive: true);
        } else {
          await File(dst).delete();
        }
      }
      if (type == FileSystemEntityType.directory) {
        await Directory(src).rename(dst);
      } else {
        await File(src).rename(dst);
      }
      return ToolResult(
        output: 'Moved $from → $to.',
        modifiedFiles: [from, to],
      );
    } catch (e) {
      return ToolResult.error('Move failed: $e');
    }
  }
}

/// Get all built-in file tools.
List<Tool> fileTools() => [
      ReadFileTool(),
      WriteFileTool(),
      EditFileTool(),
      ListFilesTool(),
      SearchCodeTool(),
      SearchSymbolsTool(),
      BatchEditFilesTool(),
      RenameSymbolTool(),
      MoveFileTool(),
    ];

