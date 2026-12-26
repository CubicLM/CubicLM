part of '../../text_processing_toolkit_service.dart';

/// Indent Tool — tool implementation (indent-tool).

TptResult _tptIndentTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final prefix = _s(v, 'prefix', '  ');
  final mode = _s(v, 'mode', 'in');
  final lines = input.split('\n');
  List<String> out;
  if (mode == 'in') {
    out = lines.map((l) => l.isEmpty ? l : '$prefix$l').toList();
  } else {
    final unit = prefix.isEmpty ? '  ' : prefix;
    out = lines.map((l) {
      if (unit.trim().isEmpty) {
        final n = unit.length;
        var i = 0;
        while (i < n && i < l.length && (l[i] == ' ' || l[i] == '\t')) {
          i++;
        }
        return l.substring(i);
      }
      return l.startsWith(unit) ? l.substring(unit.length) : l;
    }).toList();
  }
  return TptResult(
    output: out.join('\n'),
    detail: mode == 'in' ? 'Indented ${lines.length} lines.' : 'Removed indentation from ${lines.length} lines.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsIndentTool() => [
        _mult('input', 'Input', def: 'line one\nline two\nline three'),
        _txt('prefix', 'Indent prefix', def: '  '),
        _choice('mode', 'Mode', 'in|out'),
      ];
