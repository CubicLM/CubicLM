part of '../../text_processing_toolkit_service.dart';

/// JSON ↔ CSV — tool implementation (json-to-csv).

TptResult _tptJsonCsvConverter(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'j2c');
  final delim = _s(v, 'delimiter', ',');
  if (mode == 'j2c') {
    final data = _jsonDecodeOrThrow(input, 'JSON');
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

/// Declarative fields for this tool.
List<TptField> _tptFieldsJsonToCsv() => [
        _mult('input', 'JSON or CSV',
            def: '[{"name":"Alice","age":30},{"name":"Bob","age":25}]'),
        _choice('mode', 'Mode', 'j2c|c2j'),
        _txt('delimiter', 'Delimiter', def: ','),
      ];
