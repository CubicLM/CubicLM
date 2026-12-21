part of '../file_tools.dart';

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

