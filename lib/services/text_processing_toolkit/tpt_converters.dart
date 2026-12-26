part of '../text_processing_toolkit_service.dart';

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

String _tptIntToRoman(int n) {
  if (n < 1 || n > 3999) {
    throw ArgumentError('Number must be between 1 and 3999.');
  }
  const map = <List<Object>>[
    [1000, 'M'], [900, 'CM'], [500, 'D'], [400, 'CD'],
    [100, 'C'], [90, 'XC'], [50, 'L'], [40, 'XL'],
    [10, 'X'], [9, 'IX'], [5, 'V'], [4, 'IV'], [1, 'I'],
  ];
  final sb = StringBuffer();
  var rem = n;
  for (final pair in map) {
    final val = pair[0] as int;
    final sym = pair[1] as String;
    while (rem >= val) {
      sb.write(sym);
      rem -= val;
    }
  }
  return sb.toString();
}

int _tptRomanToInt(String raw) {
  final s = raw.trim().toUpperCase();
  if (s.isEmpty) throw ArgumentError('Enter a Roman numeral.');
  const map = <String, int>{
    'I': 1, 'V': 5, 'X': 10, 'L': 50, 'C': 100, 'D': 500, 'M': 1000,
  };
  var total = 0;
  var prev = 0;
  for (var i = s.length - 1; i >= 0; i--) {
    final ch = s[i];
    final cur = map[ch];
    if (cur == null) {
      throw ArgumentError('Invalid Roman numeral character: $ch');
    }
    total += cur < prev ? -cur : cur;
    prev = cur;
  }
  if (total < 1 || total > 3999 || _tptIntToRoman(total) != s) {
    throw ArgumentError('Invalid Roman numeral: $raw');
  }
  return total;
}

TptResult _tptRomanNumeralTool(Map<String, dynamic> v) {
  final input = _s(v, 'input').trim();
  final mode = _s(v, 'mode', 'n2r');
  if (input.isEmpty) throw ArgumentError('Enter a number or Roman numeral.');
  if (mode == 'r2n') {
    final n = _tptRomanToInt(input);
    return TptResult(
      output: n.toString(),
      detail: 'Roman numeral ${input.toUpperCase()} = $n.',
    );
  }
  final n = int.tryParse(input);
  if (n == null) throw ArgumentError('Invalid number: $input');
  final roman = _tptIntToRoman(n);
  return TptResult(
    output: roman,
    detail: '$n = $roman.',
    meta: {'value': n, 'roman': roman},
  );
}

// ── Base64 file ──────────────────────────────────────────────────────────

const Map<String, String> _tptMimeExt = {
  'image/png': 'png',
  'image/jpeg': 'jpg',
  'image/jpg': 'jpg',
  'image/gif': 'gif',
  'image/webp': 'webp',
  'image/bmp': 'bmp',
  'image/svg+xml': 'svg',
  'application/pdf': 'pdf',
  'application/zip': 'zip',
  'application/json': 'json',
  'application/xml': 'xml',
  'text/plain': 'txt',
  'text/html': 'html',
  'text/css': 'css',
  'text/csv': 'csv',
  'text/javascript': 'js',
  'audio/mpeg': 'mp3',
  'audio/wav': 'wav',
  'video/mp4': 'mp4',
};

const Map<String, String> _tptExtMime = {
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'gif': 'image/gif',
  'webp': 'image/webp',
  'bmp': 'image/bmp',
  'svg': 'image/svg+xml',
  'pdf': 'application/pdf',
  'zip': 'application/zip',
  'json': 'application/json',
  'xml': 'application/xml',
  'txt': 'text/plain',
  'html': 'text/html',
  'htm': 'text/html',
  'css': 'text/css',
  'csv': 'text/csv',
  'js': 'text/javascript',
  'mp3': 'audio/mpeg',
  'wav': 'audio/wav',
  'mp4': 'video/mp4',
  'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'ico': 'image/x-icon',
};

String _tptMimeFromName(String name) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  return _tptExtMime[ext] ?? 'application/octet-stream';
}

String _tptDetectMimeFromBase64(String input) {
  final m = RegExp(r'^data:([^;,]+)[^,]*;base64,', caseSensitive: false)
      .firstMatch(input.trim());
  if (m != null) return m[1]!.toLowerCase();
  final raw = input.trim();
  if (raw.startsWith('iVBORw0KGgo')) return 'image/png';
  if (raw.startsWith('/9j/')) return 'image/jpeg';
  if (raw.startsWith('R0lGOD')) return 'image/gif';
  if (raw.startsWith('UklGR')) return 'image/webp';
  if (raw.startsWith('JVBERi0')) return 'application/pdf';
  if (raw.startsWith('UEsDB')) return 'application/zip';
  if (raw.startsWith('PHN2Zy') || raw.startsWith('PD94bWwg')) return 'image/svg+xml';
  return 'application/octet-stream';
}

String _tptExtForMime(String mime) {
  if (_tptMimeExt.containsKey(mime)) return _tptMimeExt[mime]!;
  final t = mime.split('/').last;
  return t.isEmpty ? 'bin' : t;
}

String _tptMimeFromMagic(List<int> bytes) {
  bool startsWith(List<int> sig) {
    if (bytes.length < sig.length) return false;
    for (var i = 0; i < sig.length; i++) {
      if (bytes[i] != sig[i]) return false;
    }
    return true;
  }

  if (startsWith(const [0x89, 0x50, 0x4E, 0x47])) return 'image/png';
  if (startsWith(const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (startsWith(const [0x47, 0x49, 0x46, 0x38])) return 'image/gif';
  if (startsWith(const [0x25, 0x50, 0x44, 0x46])) return 'application/pdf';
  if (startsWith(const [0x50, 0x4B, 0x03, 0x04])) return 'application/zip';
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  return 'application/octet-stream';
}

TptResult _tptBase64FileTool(Map<String, dynamic> v) {
  final mode = _s(v, 'mode', 'file-to-base64');
  if (mode == 'file-to-base64') {
    final f = _f(v, 'file');
    if (f == null || f.bytes.isEmpty) {
      throw ArgumentError('Please choose a file to encode.');
    }
    final mime = _tptMimeFromName(f.name) == 'application/octet-stream'
        ? _tptMimeFromMagic(f.bytes)
        : _tptMimeFromName(f.name);
    final b64 = base64Encode(f.bytes);
    final dataUrl = 'data:$mime;base64,$b64';
    return TptResult(
      output: dataUrl,
      detail:
          'Encoded ${f.name} (${f.bytes.length} bytes) to Base64 ($mime).',
      preview: mime.startsWith('image/')
          ? TptPreview(kind: 'image', imageBytes: f.bytes)
          : null,
      meta: {'mime': mime, 'base64': b64, 'dataUrl': dataUrl},
    );
  }

  var input = _s(v, 'base64Input').trim();
  if (input.isEmpty) {
    final f = _f(v, 'file');
    if (f != null && f.bytes.isNotEmpty) {
      input = utf8.decode(f.bytes, allowMalformed: true).trim();
    }
  }
  if (input.isEmpty) {
    throw ArgumentError('Paste Base64 data to decode.');
  }
  late Uint8List bytes;
  try {
    bytes = Uint8List.fromList(_decodeBase64Any(input));
  } catch (_) {
    throw ArgumentError('Invalid Base64 string.');
  }
  final declaredMime = _tptDetectMimeFromBase64(input);
  final magicMime = _tptMimeFromMagic(bytes);
  final mime = declaredMime != 'application/octet-stream'
      ? declaredMime
      : magicMime;
  final baseName = _s(v, 'fileName', 'file').trim();
  final name = _withExtension(
    baseName.isEmpty ? 'file' : baseName,
    _tptExtForMime(mime),
  );
  return TptResult(
    output:
        'Decoded ${bytes.length} bytes → $name\nMIME type: $mime\n\nPreview (base64):\n${base64Encode(bytes).substring(0, math.min(96, base64Encode(bytes).length))}…',
    detail: 'Decoded Base64 to $name (${bytes.length} bytes, $mime).',
    artifacts: [TptArtifact(name: name, bytes: bytes, mime: mime)],
    preview: mime.startsWith('image/')
        ? TptPreview(kind: 'image', imageBytes: bytes)
        : null,
    meta: {'fileName': name, 'mime': mime, 'size': bytes.length},
  );
}

// ── JSON ↔ XML ───────────────────────────────────────────────────────────

String _tptXmlName(String raw) {
  final clean = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9_.\-:]'), '_');
  if (clean.isEmpty) return 'item';
  if (RegExp(r'^[0-9.\-]').hasMatch(clean)) return '_$clean';
  return clean;
}

String _tptJsonToXmlValue(dynamic obj, String name) {
  final tag = _tptXmlName(name);
  if (obj == null) return '<$tag/>';
  if (obj is! Map && obj is! List) {
    return '<$tag>${_tptXmlTextEscape(obj.toString())}</$tag>';
  }
  if (obj is List) {
    if (obj.isEmpty) return '<$tag/>';
    return obj.map((item) => _tptJsonToXmlValue(item, tag)).join('\n');
  }
  final map = obj as Map;
  if (map.isEmpty) return '<$tag/>';
  final attrs = <String>[];
  final children = <String>[];
  for (final e in map.entries) {
    final key = e.key.toString();
    if (key.startsWith('@')) {
      attrs.add(
        ' ${_tptXmlName(key.substring(1))}="${_tptXmlAttrEscape(e.value?.toString() ?? '')}"',
      );
    } else if (key == '#text') {
      continue;
    } else {
      children.add(_tptJsonToXmlValue(e.value, key));
    }
  }
  final attrStr = attrs.join();
  final text = map['#text']?.toString();
  if (children.isEmpty) {
    if (text != null && text.isNotEmpty) {
      return '<$tag$attrStr>${_tptXmlTextEscape(text)}</$tag>';
    }
    return '<$tag$attrStr/>';
  }
  final inner = [
    if (text != null && text.isNotEmpty) _tptXmlTextEscape(text),
    ...children,
  ].join('\n');
  return '<$tag$attrStr>\n$inner\n</$tag>';
}

TptResult _tptJsonToXmlTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  if (input.trim().isEmpty) throw ArgumentError('Enter JSON input.');
  final decoded = jsonDecode(input);
  final rootName = _s(v, 'rootName', 'root').trim();
  final root = _tptXmlName(rootName.isEmpty ? 'root' : rootName);
  final xml = _tptJsonToXmlValue(decoded, root);
  return TptResult(
    output: xml,
    detail: 'Converted JSON to XML (root <$root>).',
  );
}

dynamic _tptXmlElementToJson(XmlElement el) {
  final attrs = <String, String>{
    for (final a in el.attributes) a.name.qualified: a.value,
  };
  final elementChildren = el.children.whereType<XmlElement>().toList();
  final texts = el.children
      .where((c) => c is XmlText || c is XmlCDATA)
      .map((c) => c is XmlText ? c.value.trim() : (c as XmlCDATA).value)
      .where((t) => t.isNotEmpty)
      .toList();
  if (elementChildren.isEmpty) {
    if (attrs.isEmpty && texts.length == 1) return texts.first;
    if (attrs.isEmpty && texts.isEmpty) return '';
    final out = <String, dynamic>{};
    if (attrs.isNotEmpty) out['@attributes'] = attrs;
    if (texts.isNotEmpty) out['#text'] = texts.join(' ');
    return out;
  }
  final out = <String, dynamic>{};
  if (attrs.isNotEmpty) out['@attributes'] = attrs;
  for (final child in elementChildren) {
    final name = child.name.qualified;
    final val = _tptXmlElementToJson(child);
    if (out.containsKey(name)) {
      final existing = out[name];
      if (existing is List) {
        existing.add(val);
      } else {
        out[name] = [existing, val];
      }
    } else {
      out[name] = val;
    }
  }
  if (texts.isNotEmpty) out['#text'] = texts.join(' ');
  return out;
}

TptResult _tptXmlToJsonTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  if (input.trim().isEmpty) throw ArgumentError('Enter XML input.');
  final doc = XmlDocument.parse(input);
  final root = doc.rootElement;
  final json = _tptXmlElementToJson(root);
  final out = const JsonEncoder.withIndent('  ').convert(json);
  var nodes = 0;
  void count(XmlElement e) {
    nodes++;
    for (final c in e.children.whereType<XmlElement>()) {
      count(c);
    }
  }

  count(root);
  return TptResult(
    output: out,
    detail: 'Converted XML <${root.name.qualified}> ($nodes element${nodes == 1 ? '' : 's'}) to JSON.',
  );
}

// ── JSON ↔ CSV (Converters entry) ────────────────────────────────────────

TptResult _tptJsonCsvConverter(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'j2c');
  final delim = _s(v, 'delimiter', ',');
  if (mode == 'j2c') {
    final data = jsonDecode(input);
    final out = _tptJsonToCsv(data, delim);
    return TptResult(output: out, detail: 'Converted JSON to CSV.');
  }
  final rows = _tptCsvRows(input, delim);
  if (rows.isEmpty) {
    return const TptResult(output: '[]', detail: 'Converted CSV to JSON.');
  }
  final headers = rows.first;
  final list = <Map<String, String>>[];
  for (final r in rows.skip(1)) {
    if (r.isEmpty || (r.length == 1 && r.first.trim().isEmpty)) continue;
    list.add({
      for (var i = 0; i < headers.length; i++)
        headers[i].trim(): i < r.length ? r[i] : '',
    });
  }
  return TptResult(
    output: const JsonEncoder.withIndent('  ').convert(list),
    detail: 'Converted ${list.length} CSV row${list.length == 1 ? '' : 's'} to JSON.',
  );
}

// ── TOML parser & serializer ─────────────────────────────────────────────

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

TptResult _tptTomlConverterTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'j2t');
  if (input.trim().isEmpty) throw ArgumentError('Enter TOML or JSON input.');
  if (mode == 't2j') {
    final parsed = _tptTomlParse(input);
    return TptResult(
      output: const JsonEncoder.withIndent('  ').convert(parsed),
      detail: 'Converted TOML to JSON.',
    );
  }
  final decoded = jsonDecode(input);
  if (decoded is! Map) {
    throw ArgumentError('TOML requires a JSON object at the root.');
  }
  final out = _tptTomlEncode(decoded);
  return TptResult(
    output: out,
    detail: 'Converted JSON to TOML (${decoded.length} top-level key${decoded.length == 1 ? '' : 's'}).',
  );
}

// ── Text ↔ binary / Unicode ──────────────────────────────────────────────

TptResult _tptTextToBinaryTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'text-to-binary');
  if (mode == 'binary-to-text') {
    final clean = input.replaceAll(RegExp(r'[^01]'), '');
    if (clean.length % 8 != 0) {
      throw ArgumentError('Invalid binary string: bit count must be a multiple of 8.');
    }
    final sb = StringBuffer();
    for (var i = 0; i < clean.length; i += 8) {
      sb.writeCharCode(int.parse(clean.substring(i, i + 8), radix: 2));
    }
    return TptResult(
      output: sb.toString(),
      detail: 'Converted ${clean.length ~/ 8} byte${clean.length == 8 ? '' : 's'} to text.',
    );
  }
  final bytes = utf8.encode(input);
  final out = bytes.map((b) => b.toRadixString(2).padLeft(8, '0')).join(' ');
  return TptResult(
    output: out,
    detail: 'Converted ${bytes.length} byte${bytes.length == 1 ? '' : 's'} to ASCII binary.',
  );
}

TptResult _tptTextToUnicodeTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'text-to-unicode');
  if (mode == 'unicode-to-text') {
    final out = input.replaceAllMapped(
      RegExp(r'&#x([0-9a-fA-F]+);|&#(\d+);', caseSensitive: false),
      (m) {
        final cp = m[1] != null
            ? int.tryParse(m[1]!, radix: 16)
            : int.tryParse(m[2]!);
        return cp == null ? m[0]! : String.fromCharCode(cp);
      },
    );
    return TptResult(
      output: out,
      detail: 'Converted Unicode numeric entities to text.',
    );
  }
  final out = input.runes.map((r) => '&#$r;').join();
  return TptResult(
    output: out,
    detail: 'Converted ${input.runes.length} character${input.runes.length == 1 ? '' : 's'} to Unicode entities.',
  );
}

// ── YAML ↔ TOML / JSON ───────────────────────────────────────────────────

TptResult _tptYamlTomlTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'y2t');
  if (input.trim().isEmpty) throw ArgumentError('Enter YAML or TOML input.');
  if (mode == 't2y') {
    final parsed = _tptTomlParse(input);
    final out = _tptYamlEncode(parsed, 0, 2, false);
    return TptResult(output: out, detail: 'Converted TOML to YAML.');
  }
  final plain = _tptYamlPlain(loadYaml(input));
  if (plain is! Map) {
    throw ArgumentError('YAML root must be a mapping to convert to TOML.');
  }
  final out = _tptTomlEncode(plain);
  return TptResult(output: out, detail: 'Converted YAML to TOML.');
}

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
  final decoded = _tptLenientJsonDecode(input);
  final out = _tptYamlEncode(decoded, 0, 2, false);
  return TptResult(output: out, detail: 'Converted JSON to YAML.');
}

// ── Document converter ───────────────────────────────────────────────────

String _tptLatexToHtml(String latex) {
  var s = latex;
  // Remove comments.
  s = s.replaceAllMapped(RegExp(r'(?<!\\)%.*$', multiLine: true), (_) => '');
  // Drop preamble up to \begin{document}.
  final bodyStart = s.indexOf(r'\begin{document}');
  if (bodyStart >= 0) {
    s = s.substring(bodyStart + r'\begin{document}'.length);
  }
  final bodyEnd = s.indexOf(r'\end{document}');
  if (bodyEnd >= 0) s = s.substring(0, bodyEnd);
  s = s
      .replaceAllMapped(RegExp(r'\\section\*?\{([^{}]*)\}'), (m) => '\n<h2>${m[1]}</h2>\n')
      .replaceAllMapped(RegExp(r'\\subsection\*?\{([^{}]*)\}'), (m) => '\n<h3>${m[1]}</h3>\n')
      .replaceAllMapped(RegExp(r'\\subsubsection\*?\{([^{}]*)\}'), (m) => '\n<h4>${m[1]}</h4>\n')
      .replaceAllMapped(RegExp(r'\\textbf\{([^{}]*)\}'), (m) => '<strong>${m[1]}</strong>')
      .replaceAllMapped(RegExp(r'\\textit\{([^{}]*)\}'), (m) => '<em>${m[1]}</em>')
      .replaceAllMapped(RegExp(r'\\emph\{([^{}]*)\}'), (m) => '<em>${m[1]}</em>')
      .replaceAllMapped(RegExp(r'\\texttt\{([^{}]*)\}'), (m) => '<code>${m[1]}</code>')
      .replaceAllMapped(RegExp(r'\\underline\{([^{}]*)\}'), (m) => '<u>${m[1]}</u>')
      .replaceAllMapped(RegExp(r'\\href\{([^{}]*)\}\{([^{}]*)\}'), (m) => '<a href="${m[1]}">${m[2]}</a>')
      .replaceAllMapped(RegExp(r'\\includegraphics(?:\[[^\]]*\])?\{([^{}]*)\}'), (m) => '<img src="${m[1]}" alt="">')
      .replaceAll(RegExp(r'\\item\s*'), '\n<li>')
      .replaceAll(RegExp(r'\\begin\{itemize\}'), '<ul>')
      .replaceAll(RegExp(r'\\end\{itemize\}'), '</ul>')
      .replaceAll(RegExp(r'\\begin\{enumerate\}'), '<ol>')
      .replaceAll(RegExp(r'\\end\{enumerate\}'), '</ol>')
      .replaceAll(RegExp(r'\\begin\{[^}]*\}'), '')
      .replaceAll(RegExp(r'\\end\{[^}]*\}'), '')
      .replaceAll(r'\\', '\n')
      .replaceAll(r'\,', ' ')
      .replaceAll('~', '\u00A0')
      .replaceAllMapped(RegExp(r'\\([%$&#_{}])'), (m) => m[1]!);
  // Escape stray HTML-sensitive text while preserving tags we inserted.
  final placeholders = <String>[];
  s = s.replaceAllMapped(RegExp(r'<[^>]+>'), (m) {
    placeholders.add(m[0]!);
    return '\u0000${placeholders.length - 1}\u0000';
  });
  s = s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
  for (var i = 0; i < placeholders.length; i++) {
    s = s.replaceAll('\u0000$i\u0000', placeholders[i]);
  }
  s = s.replaceAllMapped(RegExp(r'<li>([\s\S]*?)(?=\n<li>|\n</[ou]l>|$)'), (m) {
    return '<li>${m[1]!.trim()}</li>';
  });
  final blocks = s
      .split(RegExp(r'\n\s*\n'))
      .map((b) => b.trim())
      .where((b) => b.isNotEmpty)
      .map((b) {
    if (RegExp(r'^<(h[1-6]|ul|ol|li|p|div|blockquote|pre|table)\b').hasMatch(b)) {
      return b;
    }
    return '<p>${b.replaceAll('\n', ' ')}</p>';
  }).join('\n');
  return blocks;
}

String _tptPlainTextToHtml(String text) {
  final paras = text
      .replaceAll('\r\n', '\n')
      .split(RegExp(r'\n\s*\n'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .map((p) => '<p>${_htmlEscape(p).replaceAll('\n', '<br>')}</p>')
      .join('\n');
  return paras;
}

String _tptAddTocToHtml(String html) {
  final toc = StringBuffer('<nav class="toc">\n');
  final headings = <String>[];
  var n = 0;
  final withIds = html.replaceAllMapped(
    RegExp(r'<(h[1-3])>([\s\S]*?)</\1>', caseSensitive: false),
    (m) {
      final level = int.parse(m[1]!.substring(1));
      final label = _stripHtmlTags(m[2]!);
      final id = 'toc-${++n}';
      headings.add(
        '  <a class="toc-h$level" href="#$id">${_htmlEscape(label)}</a>',
      );
      return '<${m[1]} id="$id">${m[2]}</${m[1]}>';
    },
  );
  if (headings.isEmpty) return withIds;
  toc.writeln(headings.join('\n'));
  toc.writeln('</nav>');
  return '${toc.toString()}$withIds';
}

String _tptWrapHtmlDocument(String body, {String title = 'Document'}) {
  final hasBody = RegExp(r'<body[\s>]', caseSensitive: false).hasMatch(body);
  final content = hasBody ? body : '<body>\n$body\n</body>';
  if (RegExp(r'<!DOCTYPE|<html', caseSensitive: false).hasMatch(body)) {
    if (body.contains('<head') || body.contains('<html')) return body;
  }
  return '<!DOCTYPE html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n'
      '<meta name="viewport" content="width=device-width, initial-scale=1">\n'
      '<title>${_htmlEscape(title)}</title>\n</head>\n$content\n</html>';
}

Uint8List _tptDocxFromPlainText(String text, {String title = 'Document'}) {
  String esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  final paras = StringBuffer();
  for (final line in lines) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) {
      paras.writeln('<w:p/>');
      continue;
    }
    final isHeading = line.startsWith('#');
    final heading = isHeading
        ? trimmed.replaceFirst(RegExp(r'^#+\s*'), '')
        : trimmed;
    paras.writeln(
      '<w:p>${isHeading ? '<w:pPr><w:pStyle w:val="Heading1"/></w:pPr>' : ''}'
      '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/></w:rPr>'
      '<w:t xml:space="preserve">${esc(heading)}</w:t></w:r></w:p>',
    );
  }
  final documentXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:body>${paras.toString()}<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
      '<w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/>'
      '</w:sectPr></w:body></w:document>';
  const contentTypes = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '</Types>';
  const rels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
      '</Relationships>';
  const docRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"/>';
  return _makeZip({
    '[Content_Types].xml': _textBytes(contentTypes),
    '_rels/.rels': _textBytes(rels),
    'word/document.xml': _textBytes(documentXml),
    'word/_rels/document.xml.rels': _textBytes(docRels),
  });
}

String _tptDocxToText(List<int> bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final doc = archive.files.firstWhere(
    (f) => f.name == 'word/document.xml',
    orElse: () => throw ArgumentError('Invalid DOCX: word/document.xml missing.'),
  );
  final xml = utf8.decode(doc.content as List<int>, allowMalformed: true);
  final parsed = XmlDocument.parse(xml);
  final sb = StringBuffer();
  for (final p in parsed.descendants.whereType<XmlElement>()) {
    if (p.name.local == 'p') {
      final texts = p.descendants
          .whereType<XmlElement>()
          .where((e) => e.name.local == 't')
          .map((e) => e.innerText)
          .join();
      if (texts.isNotEmpty) sb.writeln(texts);
    }
  }
  return sb.toString().trim();
}

String _tptPdfExtractText(List<int> bytes) {
  sf.PdfDocument? doc;
  try {
    doc = sf.PdfDocument(inputBytes: bytes);
    return sf.PdfTextExtractor(doc).extractText();
  } finally {
    try {
      doc?.dispose();
    } catch (_) {}
  }
}

Future<Uint8List> _tptTextToPdfBytes(String text) async {
  final doc = pw.Document();
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  doc.addPage(
    pw.MultiPage(
      pageFormat: pdf.PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build: (context) {
        final widgets = <pw.Widget>[];
        for (final line in lines) {
          final isHeading = line.startsWith('#');
          final content = line.replaceFirst(RegExp(r'^#+\s*'), '').trim();
          if (content.isEmpty) {
            widgets.add(pw.SizedBox(height: 8));
          } else if (isHeading) {
            widgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 6, top: 4),
                child: pw.Text(
                  content,
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            );
          } else {
            widgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: pw.Text(content, style: const pw.TextStyle(fontSize: 11)),
              ),
            );
          }
        }
        if (widgets.isEmpty) {
          widgets.add(pw.Text('(empty document)'));
        }
        return widgets;
      },
    ),
  );
  return doc.save();
}

Future<TptResult> _tptDocConverter(Map<String, dynamic> v) async {
  final inputFormatSel = _s(v, 'inputFormat', 'auto');
  final outputFormat = _s(v, 'outputFormat', 'html');
  final standalone = _b(v, 'standalone', true);
  final toc = _b(v, 'toc');
  final file = _f(v, 'file');
  var text = _s(v, 'input');

  var inputFormat = inputFormatSel;
  String? ext;
  if (file != null && file.bytes.isNotEmpty) {
    final name = file.name;
    final dot = name.lastIndexOf('.');
    if (dot >= 0) ext = name.substring(dot + 1).toLowerCase();
    if (inputFormat == 'auto' && ext != null) {
      const extMap = {
        'md': 'markdown', 'markdown': 'markdown', 'html': 'html',
        'htm': 'html', 'tex': 'latex', 'latex': 'latex', 'txt': 'text',
        'pdf': 'pdf', 'text': 'text', 'docx': 'docx',
      };
      inputFormat = extMap[ext] ?? inputFormat;
    }
    final bytes = file.bytes;
    final isPdf = inputFormat == 'pdf' ||
        (bytes.length >= 4 &&
            bytes[0] == 0x25 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x44 &&
            bytes[3] == 0x46);
    final isZip = bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4B;
    try {
      if (isPdf) {
        inputFormat = 'pdf';
        text = _tptPdfExtractText(bytes);
      } else if (isZip && (ext == 'docx' || inputFormat == 'docx')) {
        text = _tptDocxToText(bytes);
        inputFormat = 'docx';
      } else if (text.trim().isEmpty) {
        text = utf8.decode(bytes, allowMalformed: true);
      }
    } on ArgumentError {
      rethrow;
    } catch (e) {
      throw ArgumentError('Could not read ${file.name}: $e');
    }
  }

  if (inputFormat == 'auto') {
    final t = text.trimLeft();
    if (RegExp(r'^%PDF-').hasMatch(t)) {
      inputFormat = 'pdf';
    } else if (RegExp(r'^<!doctype html|^<html[\s>]|<body[\s>]|<p[\s>]',
            caseSensitive: false)
        .hasMatch(t)) {
      inputFormat = 'html';
    } else if (RegExp(r'^\\documentclass|^\\begin\{document\}|\\section\{',
            multiLine: true)
        .hasMatch(t)) {
      inputFormat = 'latex';
    } else if (RegExp(r'^#{1,6}\s|^\s*[-*+]\s|\*\*[^*]+\*\*|\[[^\]]+\]\([^)]+\)',
            multiLine: true)
        .hasMatch(t)) {
      inputFormat = 'markdown';
    } else {
      inputFormat = 'text';
    }
  }

  if (inputFormat == 'pdf' && file == null) {
    throw ArgumentError('Choose a PDF file to extract text from.');
  }
  if (inputFormat == 'docx' && file == null) {
    throw ArgumentError('Choose a DOCX file to convert.');
  }
  if (text.trim().isEmpty && (file == null || file.bytes.isEmpty)) {
    throw ArgumentError('Please choose a file or paste text to convert.');
  }

  // Build an HTML representation as the hub format.
  late String htmlBody;
  switch (inputFormat) {
    case 'markdown':
      htmlBody = _tptMarkdownToHtml(text);
    case 'html':
      htmlBody = text;
    case 'latex':
      htmlBody = _tptLatexToHtml(text);
    case 'pdf':
    case 'docx':
    case 'text':
    default:
      htmlBody = _tptPlainTextToHtml(text);
  }

  if (toc) htmlBody = _tptAddTocToHtml(htmlBody);

  String plainText() {
    if (inputFormat == 'text' || inputFormat == 'pdf' || inputFormat == 'docx') {
      return text.trim();
    }
    if (inputFormat == 'markdown' && outputFormat == 'markdown') {
      return text;
    }
    return _stripHtmlTags(htmlBody);
  }

  final titleMatch = RegExp(r'<h1[^>]*>([\s\S]*?)</h1>', caseSensitive: false)
      .firstMatch(htmlBody);
  final title = titleMatch != null
      ? _stripHtmlTags(titleMatch[1]!)
      : (file != null ? _fileNameBase(file) : 'Document');

  switch (outputFormat) {
    case 'html':
      final out = standalone ? _tptWrapHtmlDocument(htmlBody, title: title) : htmlBody;
      return TptResult(
        output: out,
        detail:
            'Converted ${inputFormat.toUpperCase()} → HTML (${utf8.encode(out).length} bytes${standalone ? ', standalone' : ''}).',
        meta: {'inputFormat': inputFormat, 'outputFormat': 'html'},
      );
    case 'markdown':
      final md = inputFormat == 'markdown'
          ? text
          : _tptHtmlToMarkdown(htmlBody);
      return TptResult(
        output: md,
        detail:
            'Converted ${inputFormat.toUpperCase()} → Markdown (${md.split('\n').length} lines).',
        meta: {'inputFormat': inputFormat, 'outputFormat': 'markdown'},
      );
    case 'text':
      final out = plainText();
      return TptResult(
        output: out,
        detail: 'Converted ${inputFormat.toUpperCase()} → plain text.',
        meta: {'inputFormat': inputFormat, 'outputFormat': 'text'},
      );
    case 'pdf':
      final body = inputFormat == 'markdown'
          ? text
          : (inputFormat == 'html'
              ? _tptHtmlToMarkdown(htmlBody)
              : (_stripHtmlTags(htmlBody)));
      final bytes = await _tptTextToPdfBytes(body.trim());
      final name = _withExtension(file != null ? _fileNameBase(file) : 'output', 'pdf');
      return TptResult(
        output: 'Generated $name (${bytes.length} bytes) from $inputFormat input.',
        detail: 'Converted ${inputFormat.toUpperCase()} → PDF ($name).',
        artifacts: [TptArtifact(name: name, bytes: bytes, mime: 'application/pdf')],
        meta: {'inputFormat': inputFormat, 'outputFormat': 'pdf', 'size': bytes.length},
      );
    case 'docx':
      final mdLike = inputFormat == 'markdown'
          ? text
          : (inputFormat == 'html' ? _tptHtmlToMarkdown(htmlBody) : plainText());
      final xmlText = mdLike
          .split('\n')
          .map((l) {
        final trimmed = l.trim();
        if (trimmed.isEmpty) return '';
        final mdHeading = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(trimmed);
        if (mdHeading != null) return '# ${mdHeading[2]}';
        return trimmed.replaceAll(RegExp(r'\*\*([^*]+)\*\*'), r'$1');
      }).join('\n');
      final bytes = _tptDocxFromPlainText(xmlText, title: title);
      final name = _withExtension(file != null ? _fileNameBase(file) : 'output', 'docx');
      return TptResult(
        output: 'Generated $name (${bytes.length} bytes) from $inputFormat input.',
        detail: 'Converted ${inputFormat.toUpperCase()} → DOCX ($name).',
        artifacts: [
          TptArtifact(
            name: name,
            bytes: bytes,
            mime:
                'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          ),
        ],
        meta: {'inputFormat': inputFormat, 'outputFormat': 'docx', 'size': bytes.length},
      );
  }
  throw ArgumentError('Unsupported output format: $outputFormat');
}
