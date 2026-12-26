part of '../../text_processing_toolkit_service.dart';

/// Unicode Inspector — tool implementation (unicode-inspector).

TptResult _advUnicodeInspector(Map<String, dynamic> v) {
  final text = _s(v, 'text');
  if (text.isEmpty) throw ArgumentError('Enter text to inspect.');
  final runes = text.runes.toList();
  final sb = StringBuffer();
  sb.writeln('UNICODE INSPECTOR — ${runes.length} codepoint${runes.length == 1 ? '' : 's'}, ${text.length} UTF-16 units, ${utf8.encode(text).length} UTF-8 bytes');
  sb.writeln('─' * 72);
  sb.writeln('${'#'.padRight(5)}${'Char'.padRight(8)}${'Codepoint'.padRight(12)}${'UTF-8'.padRight(20)}${'UTF-16'.padRight(14)}Name');
  for (var i = 0; i < runes.length; i++) {
    final cp = runes[i];
    final ch = String.fromCharCode(cp);
    final display = cp == 0x20
        ? '(space)'
        : cp == 0x0A
            ? '(LF)'
            : cp == 0x09
                ? '(tab)'
                : cp < 0x20
                    ? '(ctrl)'
                    : ch;
    final utf8Bytes = utf8.encode(ch).map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
    final utf16 = ch.codeUnits.map((u) => u.toRadixString(16).padLeft(4, '0')).join(' ');
    sb.writeln('${(i + 1).toString().padRight(5)}${display.padRight(8)}U+${cp.toRadixString(16).toUpperCase().padLeft(4, '0')}${' '.padRight(6)}${utf8Bytes.padRight(20)}${utf16.padRight(14)}${_advUnicodeName(cp)}');
  }
  final clusters = _advEmojiClusters(text);
  sb.writeln('');
  sb.writeln('Grapheme clusters (approx): ${text.split(RegExp(r'(?<=\n)|(?=\n)')).length > 1 ? runes.length : runes.length} codepoints; emoji clusters detected: ${clusters.length}${clusters.isEmpty ? '' : ' — ${clusters.join(' ')}'}');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Inspected ${runes.length} codepoint${runes.length == 1 ? '' : 's'} (${text.length} UTF-16 units).',
    meta: {'codepoints': runes.length, 'utf16Units': text.length, 'utf8Bytes': utf8.encode(text).length},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsUnicodeInspector() => [
        _mult('text', 'Text', def: 'Hello 👋 mañana'),
      ];
