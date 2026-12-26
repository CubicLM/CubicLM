part of '../../text_processing_toolkit_service.dart';

/// YAML ↔ JSON — tool implementation (yaml-json).

dynamic _tptLenientJsonDecode(String input) {
  try {
    return jsonDecode(input);
  } catch (_) {
    // Strip comments and trailing commas, then retry.
    var s = input;
    final sb = StringBuffer();
    var i = 0;
    var inString = false;
    String? quote;
    while (i < s.length) {
      final c = s[i];
      if (inString) {
        sb.write(c);
        if (c == '\\' && i + 1 < s.length) {
          sb.write(s[i + 1]);
          i += 2;
          continue;
        }
        if (c == quote) inString = false;
        i++;
        continue;
      }
      if (c == '"' || c == "'") {
        inString = true;
        quote = c;
        sb.write(c);
        i++;
        continue;
      }
      if (c == '/' && i + 1 < s.length && s[i + 1] == '/') {
        while (i < s.length && s[i] != '\n') {
          i++;
        }
        continue;
      }
      if (c == '/' && i + 1 < s.length && s[i + 1] == '*') {
        final end = s.indexOf('*/', i + 2);
        i = end < 0 ? s.length : end + 2;
        continue;
      }
      sb.write(c);
      i++;
    }
    s = sb
        .toString()
        .replaceAll(RegExp(r',(\s*[}\]])'), r'$1')
        .replaceAllMapped(RegExp(r"'([^'\\]*(?:\\.[^'\\]*)*)'"), (m) {
          return jsonEncode(m[1]!.replaceAll(r"\'", "'").replaceAll(r'\\', r'\'));
        });
    return jsonDecode(s);
  }
}

TptResult _tptYamlJsonTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'j2y');
  if (input.trim().isEmpty) throw ArgumentError('Enter JSON or YAML input.');
  if (mode == 'y2j') {
    final plain = _tptYamlPlain(loadYaml(input));
    return TptResult(
      output: const JsonEncoder.withIndent('  ').convert(plain),
      detail: 'Converted YAML to JSON.',
    );
  }
  dynamic decoded;
  try {
    decoded = _tptLenientJsonDecode(input);
  } on FormatException catch (e) {
    throw ArgumentError('Invalid JSON: ${e.message} (at character ${e.offset}).');
  }
  final out = _tptYamlEncode(decoded, 0, 2, false);
  return TptResult(output: out, detail: 'Converted JSON to YAML.');
}

// ── Document converter ───────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsYamlJson() => [
        _mult('input', 'Input', def: '{\n  "name": "tpt",\n  "tools": ["sort", "dedupe"]\n}'),
        _choice('mode', 'Mode', 'j2y|y2j'),
      ];
