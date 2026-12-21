part of '../file_tools.dart';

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

