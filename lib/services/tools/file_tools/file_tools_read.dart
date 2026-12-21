part of '../file_tools.dart';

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

