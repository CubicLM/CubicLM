part of '../../text_processing_toolkit_service.dart';

/// CSV ↔ JSON — tool implementation (csv-json).

TptResult _tptCsvJsonTool(String input, String mode, String delimiter) {
  if (mode == 'j2c') {
    final data = jsonDecode(input);
    return TptResult(
      output: _tptJsonToCsv(data, delimiter),
      detail: 'Converted JSON to CSV.',
    );
  }
  final rows = _tptCsvRows(input, delimiter);
  if (rows.isEmpty) {
    return const TptResult(output: '[]', detail: 'Converted CSV to JSON.');
  }
  final headers = rows.first;
  final list = <Map<String, String>>[];
  for (final row in rows.skip(1)) {
    if (row.isEmpty || (row.length == 1 && row.first.trim().isEmpty)) continue;
    final obj = <String, String>{};
    for (var i = 0; i < headers.length; i++) {
      obj[headers[i].trim()] = i < row.length ? row[i] : '';
    }
    list.add(obj);
  }
  return TptResult(
    output: const JsonEncoder.withIndent('  ').convert(list),
    detail: 'Converted ${list.length} CSV row${list.length == 1 ? '' : 's'} to JSON.',
  );
}

TptResult _tptCsvJson(Map<String, dynamic> v) {
  return _tptCsvJsonTool(
    _s(v, 'input'),
    _s(v, 'mode', 'c2j'),
    _s(v, 'delim', ','),
  );
}

// ── XML formatter ──────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsCsvJson() => [
        _mult('input', 'CSV / JSON',
            def: 'name,age\nAlice,30\nBob,25', rows: 5),
        _choice('mode', 'Mode', 'c2j|j2c', def: 'c2j'),
        _txt('delim', 'Delimiter', def: ','),
      ];
