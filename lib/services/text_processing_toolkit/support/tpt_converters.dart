part of '../../text_processing_toolkit_service.dart';

/// Converter tools: Roman numerals, Base64 files, JSON/XML/CSV/TOML/YAML,
/// binary, Unicode and document conversion.

Future<TptResult?> _runTptConverterTool(
  String slug,
  Map<String, dynamic> v,
) async {
  switch (slug) {
    case 'roman-numeral':
      return _tptRomanNumeralTool(v);
    case 'base64-file':
      return _tptBase64FileTool(v);
    case 'json-to-xml':
      return _tptJsonToXmlTool(v);
    case 'xml-to-json':
      return _tptXmlToJsonTool(v);
    case 'json-to-csv':
      return _tptJsonCsvConverter(v);
    case 'toml-converter':
      return _tptTomlConverterTool(v);
    case 'text-to-binary':
      return _tptTextToBinaryTool(v);
    case 'text-to-unicode':
      return _tptTextToUnicodeTool(v);
    case 'yaml-toml':
      return _tptYamlTomlTool(v);
    case 'yaml-json':
      return _tptYamlJsonTool(v);
    case 'doc-converter':
      return _tptDocConverter(v);
  }
  return null;
}

// ── YAML helpers (shared with YAML Prettify) ─────────────────────────────

dynamic _tptYamlPlain(dynamic x) {
  if (x is YamlMap) {
    final out = <String, dynamic>{};
    x.forEach((k, val) => out[k.toString()] = _tptYamlPlain(val));
    return out;
  }
  if (x is Map) {
    return <String, dynamic>{
      for (final e in x.entries) e.key.toString(): _tptYamlPlain(e.value),
    };
  }
  if (x is YamlList) return x.map(_tptYamlPlain).toList();
  if (x is List) return x.map(_tptYamlPlain).toList();
  return x;
}

String _tptYamlScalar(dynamic value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is num) return value.toString();
  final s = value.toString();
  if (s.isEmpty) return "''";
  final needsQuote = s.trim() != s ||
      RegExp(r'''[:#\[\]{},&*!|>'"%@`\n\r\t]''').hasMatch(s) ||
      RegExp(r'^(true|false|null|yes|no|on|off|~|[+-]?[0-9.]+)$',
              caseSensitive: false)
          .hasMatch(s) ||
      s.startsWith('- ') ||
      s.startsWith('? ');
  if (needsQuote || s.contains('\n')) return jsonEncode(s);
  return s;
}

String _tptYamlKey(String key) {
  if (RegExp(r'^[A-Za-z_][A-Za-z0-9_.\-/]*$').hasMatch(key) &&
      !RegExp(r'^(true|false|null|yes|no|on|off|~)$', caseSensitive: false)
          .hasMatch(key)) {
    return key;
  }
  return jsonEncode(key);
}

String _tptYamlEncode(dynamic value, int level, int indent, bool sortKeys) {
  final pad = ' ' * (level * indent);
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList();
    if (sortKeys) keys.sort();
    if (keys.isEmpty) return '$pad{}';
    final lines = <String>[];
    for (final k in keys) {
      final val = value[k];
      final key = _tptYamlKey(k);
      if (val is Map && val.isNotEmpty) {
        lines.add('$pad$key:');
        lines.add(_tptYamlEncode(val, level + 1, indent, sortKeys));
      } else if (val is List && val.isNotEmpty) {
        lines.add('$pad$key:');
        lines.add(_tptYamlEncode(val, level + 1, indent, sortKeys));
      } else if (val is Map) {
        lines.add('$pad$key: {}');
      } else if (val is List) {
        lines.add('$pad$key: []');
      } else {
        lines.add('$pad$key: ${_tptYamlScalar(val)}');
      }
    }
    return lines.join('\n');
  }
  if (value is List) {
    if (value.isEmpty) return '$pad[]';
    final lines = <String>[];
    for (final item in value) {
      if (item is Map && item.isNotEmpty) {
        final child = _tptYamlEncode(item, level + 1, indent, sortKeys);
        final childLines = child.split('\n');
        final first = childLines.first.trimLeft();
        lines.add('$pad- $first');
        for (final l in childLines.skip(1)) {
          lines.add(l);
        }
      } else if (item is List && item.isNotEmpty) {
        lines.add('$pad-');
        lines.add(_tptYamlEncode(item, level + 1, indent, sortKeys));
      } else if (item is Map) {
        lines.add('$pad- {}');
      } else if (item is List) {
        lines.add('$pad- []');
      } else {
        lines.add('$pad- ${_tptYamlScalar(item)}');
      }
    }
    return lines.join('\n');
  }
  return '$pad${_tptYamlScalar(value)}';
}

// ── Roman numerals ───────────────────────────────────────────────────────

class _TptTomlParser {
  final String src;
  int pos = 0;
  int line = 1;
  final Map<String, dynamic> root = <String, dynamic>{};
  late Map<String, dynamic> current;

  _TptTomlParser(this.src) {
    current = root;
  }

  Never _err(String msg) => throw ArgumentError('TOML error (line $line): $msg');

  bool get _eof => pos >= src.length;
  String get _ch => src[pos];

  void _skipSpaces() {
    while (!_eof && (src[pos] == ' ' || src[pos] == '\t')) {
      pos++;
    }
  }

  void _skipComment() {
    if (!_eof && _ch == '#') {
      while (!_eof && _ch != '\n') {
        pos++;
      }
    }
  }

  void _skipWs({bool newlines = true}) {
    while (!_eof) {
      final c = _ch;
      if (c == ' ' || c == '\t' || c == '\r') {
        pos++;
      } else if (c == '\n' && newlines) {
        line++;
        pos++;
      } else if (c == '#') {
        _skipComment();
      } else {
        break;
      }
    }
  }

  void _expectEol() {
    _skipSpaces();
    _skipComment();
    if (_eof) return;
    if (_ch == '\r') pos++;
    if (_eof || _ch == '\n') {
      if (!_eof) {
        pos++;
        line++;
      }
      return;
    }
    _err('unexpected character "$_ch"');
  }

  String _parseBasicString({bool multiline = false}) {
    final sb = StringBuffer();
    if (multiline) {
      if (pos + 2 < src.length && src.substring(pos, pos + 3) == '"""') {
        pos += 3;
        if (!_eof && _ch == '\n') {
          pos++;
          line++;
        } else if (!_eof && _ch == '\r') {
          pos++;
          if (!_eof && _ch == '\n') {
            pos++;
            line++;
          }
        }
        while (!_eof) {
          if (src.startsWith('"""', pos)) {
            // Up to two extra quotes may belong to the content.
            var q = 3;
            while (pos + q < src.length && src[pos + q] == '"' && q < 5) {
              q++;
            }
            sb.write('"' * (q - 3));
            pos += q;
            return sb.toString();
          }
          final c = _ch;
          if (c == '\\') {
            if (pos + 1 < src.length &&
                (src[pos + 1] == '\n' || src[pos + 1] == '\r')) {
              pos++;
              while (!_eof && (_ch == ' ' || _ch == '\t' || _ch == '\n' || _ch == '\r')) {
                if (_ch == '\n') line++;
                pos++;
              }
              continue;
            }
            sb.write(_parseEscape());
            continue;
          }
          if (c == '\n') line++;
          sb.write(c);
          pos++;
        }
        _err('unterminated multiline string');
      }
    }
    pos++; // opening quote
    while (!_eof) {
      final c = _ch;
      if (c == '"') {
        pos++;
        return sb.toString();
      }
      if (c == '\n' || c == '\r') _err('newline in basic string');
      if (c == '\\') {
        sb.write(_parseEscape());
        continue;
      }
      sb.write(c);
      pos++;
    }
    _err('unterminated string');
  }

  String _parseEscape() {
    pos++; // backslash
    if (_eof) _err('unterminated escape');
    final c = _ch;
    pos++;
    switch (c) {
      case 'b':
        return '\b';
      case 't':
        return '\t';
      case 'n':
        return '\n';
      case 'f':
        return '\f';
      case 'r':
        return '\r';
      case '"':
        return '"';
      case '\\':
        return '\\';
      case 'u':
        final hex = _takeHex(4);
        return String.fromCharCode(int.parse(hex, radix: 16));
      case 'U':
        final hex = _takeHex(8);
        return String.fromCharCode(int.parse(hex, radix: 16));
      default:
        _err('invalid escape \\$c');
    }
  }

  String _takeHex(int n) {
    if (pos + n > src.length) _err('invalid unicode escape');
    final h = src.substring(pos, pos + n);
    if (!RegExp(r'^[0-9a-fA-F]+$').hasMatch(h)) _err('invalid unicode escape');
    pos += n;
    return h;
  }

  String _parseLiteralString({bool multiline = false}) {
    if (multiline) {
      if (pos + 2 < src.length && src.substring(pos, pos + 3) == "'''") {
        pos += 3;
        if (!_eof && _ch == '\n') {
          pos++;
          line++;
        } else if (!_eof && _ch == '\r') {
          pos++;
          if (!_eof && _ch == '\n') {
            pos++;
            line++;
          }
        }
        final end = src.indexOf("'''", pos);
        if (end < 0) _err('unterminated multiline literal string');
        final val = src.substring(pos, end);
        line += '\n'.allMatches(val).length;
        pos = end + 3;
        return val;
      }
    }
    pos++;
    final end = src.indexOf("'", pos);
    if (end < 0) _err('unterminated literal string');
    final val = src.substring(pos, end);
    if (val.contains('\n')) _err('newline in literal string');
    pos = end + 1;
    return val;
  }

  String _parseKeySegment() {
    _skipSpaces();
    if (_eof) _err('expected key');
    final c = _ch;
    if (c == '"') {
      if (src.startsWith('"""', pos)) _err('multiline key not allowed');
      return _parseBasicString();
    }
    if (c == "'") {
      if (src.startsWith("'''", pos)) _err('multiline key not allowed');
      return _parseLiteralString();
    }
    final start = pos;
    while (!_eof && RegExp(r'[A-Za-z0-9_-]').hasMatch(_ch)) {
      pos++;
    }
    if (pos == start) _err('invalid key starting with "$c"');
    return src.substring(start, pos);
  }

  List<String> _parseKeyPath() {
    final parts = <String>[];
    while (true) {
      parts.add(_parseKeySegment());
      _skipSpaces();
      if (!_eof && _ch == '.') {
        pos++;
        continue;
      }
      break;
    }
    return parts;
  }

  dynamic _parseValue() {
    _skipSpaces();
    if (_eof) _err('expected value');
    final c = _ch;
    if (c == '"') {
      return _parseBasicString(multiline: src.startsWith('"""', pos));
    }
    if (c == "'") {
      return _parseLiteralString(multiline: src.startsWith("'''", pos));
    }
    if (c == '[') return _parseArray();
    if (c == '{') return _parseInlineTable();
    // Bare token (number, bool, date).
    final start = pos;
    while (!_eof) {
      final x = _ch;
      if (x == '\n' || x == '\r' || x == '#' || x == ',' || x == ']' || x == '}') {
        break;
      }
      // Date-time with a space between date and time.
      if (x == ' ' &&
          RegExp(r'^\d{4}-\d{2}-\d{2}$')
              .hasMatch(src.substring(start, pos))) {
        final rest = src.substring(pos + 1);
        if (RegExp(r'^\d{2}:\d{2}').hasMatch(rest)) {
          pos++;
          continue;
        }
      }
      pos++;
    }
    final token = src.substring(start, pos).trim();
    if (token.isEmpty) _err('expected value');
    if (token == 'true') return true;
    if (token == 'false') return false;
    final cleaned = token.replaceAll('_', '');
    if (RegExp(r'^[+-]?0x[0-9a-fA-F]+$').hasMatch(cleaned)) {
      final neg = cleaned.startsWith('-');
      final body = cleaned.replaceFirst(RegExp(r'^[+-]'), '').substring(2);
      final v = BigInt.parse(body, radix: 16).toInt();
      return neg ? -v : v;
    }
    if (RegExp(r'^[+-]?0o[0-7]+$').hasMatch(cleaned)) {
      final neg = cleaned.startsWith('-');
      final body = cleaned.replaceFirst(RegExp(r'^[+-]'), '').substring(2);
      final v = BigInt.parse(body, radix: 8).toInt();
      return neg ? -v : v;
    }
    if (RegExp(r'^[+-]?0b[01]+$').hasMatch(cleaned)) {
      final neg = cleaned.startsWith('-');
      final body = cleaned.replaceFirst(RegExp(r'^[+-]'), '').substring(2);
      final v = BigInt.parse(body, radix: 2).toInt();
      return neg ? -v : v;
    }
    if (RegExp(r'^[+-]?\d+$').hasMatch(cleaned)) {
      return int.tryParse(cleaned) ?? double.tryParse(cleaned);
    }
    if (RegExp(r'^[+-]?(inf|nan)$').hasMatch(cleaned)) {
      if (cleaned.endsWith('nan')) return double.nan;
      return cleaned.startsWith('-') ? double.negativeInfinity : double.infinity;
    }
    if (RegExp(r'^[+-]?(\d+\.\d*|\.\d+|\d+)([eE][+-]?\d+)?$')
        .hasMatch(cleaned)) {
      return double.parse(cleaned);
    }
    // Dates and times are preserved as strings (JSON has no date type).
    if (RegExp(r'^\d{4}-\d{2}-\d{2}([T ]\d{2}:\d{2}(:\d{2}(\.\d+)?)?([Zz]|[+-]\d{2}:\d{2})?)?$')
            .hasMatch(token) ||
        RegExp(r'^\d{2}:\d{2}(:\d{2}(\.\d+)?)?$').hasMatch(token)) {
      return token;
    }
    _err('invalid value "$token"');
  }

  List<dynamic> _parseArray() {
    pos++; // [
    final out = <dynamic>[];
    while (true) {
      _skipWs();
      if (_eof) _err('unterminated array');
      if (_ch == ']') {
        pos++;
        return out;
      }
      out.add(_parseValue());
      _skipWs();
      if (_eof) _err('unterminated array');
      if (_ch == ',') {
        pos++;
        continue;
      }
      if (_ch == ']') {
        pos++;
        return out;
      }
      _err('expected "," or "]" in array');
    }
  }

  Map<String, dynamic> _parseInlineTable() {
    pos++; // {
    final out = <String, dynamic>{};
    _skipWs(newlines: false);
    if (!_eof && _ch == '}') {
      pos++;
      return out;
    }
    while (true) {
      _skipWs(newlines: false);
      final path = _parseKeyPath();
      _skipSpaces();
      if (_eof || _ch != '=') _err('expected "=" in inline table');
      pos++;
      final val = _parseValue();
      var target = out;
      for (var i = 0; i < path.length - 1; i++) {
        final seg = path[i];
        final next = target[seg];
        if (next is Map<String, dynamic>) {
          target = next;
        } else {
          final m = <String, dynamic>{};
          target[seg] = m;
          target = m;
        }
      }
      target[path.last] = val;
      _skipWs(newlines: false);
      if (_eof) _err('unterminated inline table');
      if (_ch == ',') {
        pos++;
        continue;
      }
      if (_ch == '}') {
        pos++;
        return out;
      }
      _err('expected "," or "}" in inline table');
    }
  }

  Map<String, dynamic> _navigate(List<String> path, {bool arrayTable = false}) {
    var node = root;
    for (var i = 0; i < path.length; i++) {
      final seg = path[i];
      final last = i == path.length - 1;
      if (last && arrayTable) {
        final existing = node[seg];
        late Map<String, dynamic> created;
        if (existing is List) {
          created = <String, dynamic>{};
          existing.add(created);
        } else if (existing == null) {
          created = <String, dynamic>{};
          node[seg] = <dynamic>[created];
        } else {
          _err('key "$seg" is not an array of tables');
        }
        node = created;
      } else {
        final existing = node[seg];
        if (existing is Map<String, dynamic>) {
          node = existing;
        } else if (existing is List && existing.isNotEmpty && existing.last is Map<String, dynamic>) {
          node = existing.last as Map<String, dynamic>;
        } else if (existing == null) {
          final m = <String, dynamic>{};
          node[seg] = m;
          node = m;
        } else {
          _err('key "$seg" conflicts with an existing value');
        }
      }
    }
    return node;
  }

  Map<String, dynamic> parse() {
    current = root;
    while (true) {
      _skipWs();
      if (_eof) break;
      if (_ch == '[') {
        final arrayTable = src.startsWith('[[', pos);
        pos += arrayTable ? 2 : 1;
        final path = _parseKeyPath();
        _skipSpaces();
        final close = arrayTable ? ']]' : ']';
        if (!src.startsWith(close, pos)) _err('expected "$close"');
        pos += close.length;
        _expectEol();
        current = _navigate(path, arrayTable: arrayTable);
        continue;
      }
      final path = _parseKeyPath();
      _skipSpaces();
      if (_eof || _ch != '=') _err('expected "=" after key');
      pos++;
      final val = _parseValue();
      _skipSpaces();
      // Assign dotted path relative to current table.
      late Map<String, dynamic> target;
      if (path.length == 1) {
        target = current;
      } else {
        target = current;
        for (var i = 0; i < path.length - 1; i++) {
          final seg = path[i];
          final existing = target[seg];
          if (existing is Map<String, dynamic>) {
            target = existing;
          } else if (existing == null) {
            final m = <String, dynamic>{};
            target[seg] = m;
            target = m;
          } else {
            _err('key "$seg" conflicts with an existing value');
          }
        }
      }
      target[path.last] = val;
      _expectEol();
    }
    return root;
  }
}

Map<String, dynamic> _tptTomlParse(String input) {
  final cleaned = input.replaceAll('\r\n', '\n');
  final parsed = _TptTomlParser(cleaned).parse();
  return parsed;
}

String _tptTomlKey(String key) {
  if (RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(key)) return key;
  return jsonEncode(key);
}

bool _tptIsTomlTableArray(dynamic value) {
  return value is List &&
      value.isNotEmpty &&
      value.every((e) => e is Map);
}

String _tptTomlInlineValue(dynamic value) {
  if (value == null) {
    throw ArgumentError('TOML cannot represent null values.');
  }
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) {
    if (value.isNaN) return 'nan';
    if (value.isInfinite) return value.isNegative ? '-inf' : 'inf';
    return value.toString();
  }
  if (value is String) return jsonEncode(value);
  if (value is List) {
    if (value.isEmpty) return '[]';
    return '[${value.map(_tptTomlInlineValue).join(', ')}]';
  }
  if (value is Map) {
    final parts = <String>[];
    for (final e in value.entries) {
      parts.add('${_tptTomlKey(e.key.toString())} = ${_tptTomlInlineValue(e.value)}');
    }
    return '{ ${parts.join(', ')} }';
  }
  return jsonEncode(value.toString());
}

void _tptTomlWriteTable(
  Map<String, dynamic> map,
  List<String> path,
  StringBuffer out,
  [bool emitHeader = false]
) {
  if (emitHeader) {
    if (out.isNotEmpty) out.writeln();
    final header = path.map(_tptTomlKey).join('.');
    out.writeln('[$header]');
  }
  final scalars = <String>[];
  final tables = <String>[];
  final tableArrays = <String>[];
  for (final e in map.entries) {
    final key = e.key.toString();
    final val = e.value;
    if (val is Map) {
      tables.add(key);
    } else if (_tptIsTomlTableArray(val)) {
      tableArrays.add(key);
    } else {
      scalars.add(key);
    }
  }
  for (final key in scalars) {
    out.writeln('${_tptTomlKey(key)} = ${_tptTomlInlineValue(map[key])}');
  }
  for (final key in tables) {
    final sub = map[key] as Map;
    final subMap = <String, dynamic>{
      for (final e in sub.entries) e.key.toString(): e.value,
    };
    if (subMap.isEmpty) {
      if (out.isNotEmpty) out.writeln();
      out.writeln('[${[...path, key].map(_tptTomlKey).join('.')}]');
    } else {
      _tptTomlWriteTable(subMap, [...path, key], out, true);
    }
  }
  for (final key in tableArrays) {
    final list = map[key] as List;
    for (final item in list) {
      final subMap = <String, dynamic>{
        for (final e in (item as Map).entries) e.key.toString(): e.value,
      };
      if (out.isNotEmpty) out.writeln();
      out.writeln('[[${[...path, key].map(_tptTomlKey).join('.')}]]');
      _tptTomlWriteTable(subMap, [...path, key], out);
    }
  }
}

String _tptTomlEncode(dynamic value) {
  if (value is! Map) {
    throw ArgumentError('TOML documents must have a table (object) at the root.');
  }
  final map = <String, dynamic>{
    for (final e in value.entries) e.key.toString(): e.value,
  };
  final sb = StringBuffer();
  _tptTomlWriteTable(map, const [], sb);
  return sb.toString().trimRight();
}
