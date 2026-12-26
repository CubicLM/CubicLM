part of '../../text_processing_toolkit_service.dart';

/// String Escape — tool implementation (string-escape).

String _tptJsonEscapeInner(String s) {
  final encoded = jsonEncode(s);
  return encoded.substring(1, encoded.length - 1);
}

String _tptJsonUnescapeInner(String s) {
  try {
    return jsonDecode('"${s.replaceAll('"', r'\"')}"') as String;
  } catch (_) {
    return jsonDecode('"$s"') as String;
  }
}

String _tptJsEscape(String s) => s
    .replaceAll('\\', r'\\')
    .replaceAll("'", r"\'")
    .replaceAll('"', r'\"')
    .replaceAll('\n', r'\n')
    .replaceAll('\r', r'\r')
    .replaceAll('\t', r'\t')
    .replaceAll('\b', r'\b')
    .replaceAll('\f', r'\f');

String _tptJsUnescape(String s) {
  return s.replaceAllMapped(RegExp(r'\\(x[0-9a-fA-F]{2}|u\{[0-9a-fA-F]+\}|u[0-9a-fA-F]{4}|.)'), (m) {
    final e = m[1]!;
    if (e.startsWith('x')) return String.fromCharCode(int.parse(e.substring(1), radix: 16));
    if (e.startsWith('u{')) return String.fromCharCode(int.parse(e.substring(2, e.length - 1), radix: 16));
    if (e.startsWith('u') && e.length == 5) return String.fromCharCode(int.parse(e.substring(1), radix: 16));
    switch (e) {
      case 'n':
        return '\n';
      case 'r':
        return '\r';
      case 't':
        return '\t';
      case 'b':
        return '\b';
      case 'f':
        return '\f';
      case '0':
        return '\u0000';
      case 'v':
        return '\v';
      default:
        return e;
    }
  });
}

String _tptUnicodeEscape(String s) {
  final sb = StringBuffer();
  for (final r in s.runes) {
    if (r < 128) {
      sb.writeCharCode(r);
    } else if (r <= 0xFFFF) {
      sb.write('\\u${r.toRadixString(16).padLeft(4, '0')}');
    } else {
      sb.write('\\u{${r.toRadixString(16)}}');
    }
  }
  return sb.toString();
}

TptResult _tptStringEscape(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final flavor = _s(v, 'flavor', 'json');
  final mode = _s(v, 'mode', 'enc');
  String out;
  if (flavor == 'json') {
    out = mode == 'enc' ? _tptJsonEscapeInner(input) : _tptJsonUnescapeInner(input);
  } else if (flavor == 'js') {
    out = mode == 'enc' ? _tptJsEscape(input) : _tptJsUnescape(input);
  } else if (flavor == 'sql') {
    out = mode == 'enc' ? input.replaceAll("'", "''") : input.replaceAll("''", "'");
  } else {
    out = mode == 'enc'
        ? _tptUnicodeEscape(input)
        : input.replaceAllMapped(RegExp(r'\\u\{([0-9a-fA-F]+)\}|\\u([0-9a-fA-F]{4})'), (m) {
            final hex = m[1] ?? m[2]!;
            return String.fromCharCode(int.parse(hex, radix: 16));
          });
  }
  return TptResult(
    output: out,
    detail: '${mode == 'enc' ? 'Escaped' : 'Unescaped'} as ${flavor.toUpperCase()}.',
  );
}

// ── Dates & timestamps ─────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsStringEscape() => [
        _mult('input', 'Input', def: 'Hello "world"\nLine 2'),
        _choice('flavor', 'Flavor', 'json|js|sql|unicode', def: 'json'),
        _choice('mode', 'Mode', 'enc|dec', def: 'enc'),
      ];
