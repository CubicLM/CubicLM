part of '../../text_processing_toolkit_service.dart';

// ── Dev tools dispatcher ───────────────────────────────────────────────────

Future<TptResult?> _runTptDevToolImpl(
  String slug,
  Map<String, dynamic> v,
) async {
  switch (slug) {
    case 'json-minify':
      return _tptJsonMinifyTool(v);
    case 'json-formatter':
      return _tptJsonFormatterTool(v);
    case 'docker-run-to-compose':
      return _tptDockerRunToCompose(_s(v, 'input'));
    case 'regex-playground':
      return _tptRegexPlayground(v);
    case 'html-cleaner':
      return _tptHtmlCleanerTool(v);
    case 'markdown-formatter':
      return _tptMarkdownFormatterTool(v);
    case 'slug-generator':
      return _tptSlugGenerator(v);
    case 'keyword-density':
      return _tptKeywordDensity(v);
    case 'base64-encode':
      return _tptBase64Tool(v);
    case 'hash-generator':
      return _tptHashGenerator(v);
    case 'hex-binary':
      return _tptHexBinary(v);
    case 'html-entities':
      return _tptHtmlEntitiesTool(v);
    case 'jwt-decoder':
      return _tptJwtDecoder(v);
    case 'morse-code':
      return _tptMorseTool(v);
    case 'nato-phonetic':
      return _tptNatoTool(v);
    case 'shavian-transliterator':
      return _tptShavian(v);
    case 'number-base':
      return _tptNumberBase(v);
    case 'password-generator':
      return _tptPasswordGenerator(v);
    case 'sql-formatter':
      return _tptSqlFormatter(v);
    case 'string-escape':
      return _tptStringEscape(v);
    case 'timestamp-converter':
      return _tptTimestampConverter(v);
    case 'url-encoder':
      return _tptUrlEncoder(v);
    case 'url-parser':
      return _tptUrlParser(v);
    case 'uuid-generator':
      return _tptUuidGenerator(v);
    case 'color-converter':
      return _tptColorConverter(v);
    case 'csv-json':
      return _tptCsvJson(v);
    case 'xml-formatter':
      return _tptXmlFormatter(v);
    case 'yaml-prettify':
      return _tptYamlPrettify(v);
  }
  return null;
}

String _tptJsonBytesNote(String input, String output) =>
    ' ${utf8.encode(input).length} → ${utf8.encode(output).length} bytes.';

dynamic _tptSortJson(dynamic value) {
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList()..sort();
    return {for (final k in keys) k: _tptSortJson(value[k])};
  }
  if (value is List) return value.map(_tptSortJson).toList();
  return value;
}

// ── Docker run → compose ──────────────────────────────────────────────────

String _tptVisible(String s) => s
    .replaceAll('\n', r'\n')
    .replaceAll('\r', r'\r')
    .replaceAll('\t', r'\t');

// ── Markdown / HTML ────────────────────────────────────────────────────────

Uint8List _tptPointyDigest(pc.Digest digest, List<int> data) {
  final input = Uint8List.fromList(data);
  digest.update(input, 0, input.length);
  final out = Uint8List(digest.digestSize);
  digest.doFinal(out, 0);
  return out;
}

const Map<String, String> _tptNatoMap = {
  'A': 'Alfa', 'B': 'Bravo', 'C': 'Charlie', 'D': 'Delta', 'E': 'Echo',
  'F': 'Foxtrot', 'G': 'Golf', 'H': 'Hotel', 'I': 'India', 'J': 'Juliett',
  'K': 'Kilo', 'L': 'Lima', 'M': 'Mike', 'N': 'November', 'O': 'Oscar',
  'P': 'Papa', 'Q': 'Quebec', 'R': 'Romeo', 'S': 'Sierra', 'T': 'Tango',
  'U': 'Uniform', 'V': 'Victor', 'W': 'Whiskey', 'X': 'X-ray', 'Y': 'Yankee',
  'Z': 'Zulu', '0': 'Zero', '1': 'One', '2': 'Two', '3': 'Three',
  '4': 'Four', '5': 'Five', '6': 'Six', '7': 'Seven', '8': 'Eight',
  '9': 'Niner',
};

String _tptNato(String input) {
  final outLines = <String>[];
  for (final line in input.toUpperCase().split('\n')) {
    final words = <String>[];
    final buf = <String>[];
    for (final r in line.runes) {
      final c = String.fromCharCode(r);
      final mapped = _tptNatoMap[c];
      if (mapped != null) {
        buf.add(mapped);
      } else if (RegExp(r'\s').hasMatch(c)) {
        if (buf.isNotEmpty) {
          words.add(buf.join(' '));
          buf.clear();
        }
      } else {
        buf.add(c);
      }
    }
    if (buf.isNotEmpty) words.add(buf.join(' '));
    outLines.add(words.join(' / '));
  }
  return outLines.join('\n');
}

String _tptSqlRenderInline(List<String> tokens, String keywordCase) {
  final sb = StringBuffer();
  for (final t in tokens) {
    final s = _tptSqlCase(t, keywordCase);
    if (sb.isEmpty) {
      sb.write(s);
    } else if (t == ',' || t == ')' || t == '.') {
      sb.write(s);
    } else if (t == '(') {
      sb.write('(');
    } else {
      sb.write(' $s');
    }
  }
  return sb.toString();
}

// ── String escape ──────────────────────────────────────────────────────────

const List<String> _tptMonthFull = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];

List<List<String>> _tptCsvRows(String csv, String delimiter) {
  final delim = delimiter.isEmpty ? ',' : delimiter;
  final rows = <List<String>>[];
  var cur = <String>[];
  final field = StringBuffer();
  var inQuotes = false;
  var i = 0;
  while (i < csv.length) {
    final c = csv[i];
    if (inQuotes) {
      if (c == '"') {
        if (i + 1 < csv.length && csv[i + 1] == '"') {
          field.write('"');
          i += 2;
          continue;
        }
        inQuotes = false;
        i++;
        continue;
      }
      field.write(c);
      i++;
      continue;
    }
    if (c == '"' && field.isEmpty) {
      inQuotes = true;
      i++;
      continue;
    }
    if (csv.startsWith(delim, i)) {
      cur.add(field.toString());
      field.clear();
      i += delim.length;
      continue;
    }
    if (c == '\r') {
      i++;
      continue;
    }
    if (c == '\n') {
      cur.add(field.toString());
      field.clear();
      rows.add(cur);
      cur = <String>[];
      i++;
      continue;
    }
    field.write(c);
    i++;
  }
  if (field.isNotEmpty || cur.isNotEmpty) {
    cur.add(field.toString());
    rows.add(cur);
  }
  return rows;
}

String _tptJsonToCsv(dynamic json, String delimiter) {
  final delim = delimiter.isEmpty ? ',' : delimiter;
  if (json is! List || json.isEmpty) return '';
  final headers = <String>[];
  for (final row in json) {
    if (row is Map) {
      for (final k in row.keys) {
        final s = k.toString();
        if (!headers.contains(s)) headers.add(s);
      }
    }
  }
  String esc(dynamic v) {
    final s = v == null
        ? ''
        : v is Map || v is List
            ? jsonEncode(v)
            : v.toString();
    if (s.contains('"') || s.contains(delim) || s.contains('\n') || s.contains('\r')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  final lines = <String>[headers.map((h) => esc(h)).join(delim)];
  for (final row in json) {
    final r = row is Map ? row : <String, dynamic>{};
    lines.add(headers.map((h) => esc(r[h])).join(delim));
  }
  return lines.join('\n');
}

String _tptXmlAttrEscape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _tptXmlTextEscape(String s) =>
    s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
