part of '../../text_processing_toolkit_service.dart';

/// Glyph Browser — tool implementation (glyph-browser).

TptResult _tptGlyphBrowser(Map<String, dynamic> v) {
  final category = _s(v, 'category', 'basic-latin');
  final search = _s(v, 'search').trim().toLowerCase();
  final startHex = _s(v, 'start').trim().replaceFirst(RegExp(r'^(0x|U\+)', caseSensitive: false), '');
  final endHex = _s(v, 'end').trim().replaceFirst(RegExp(r'^(0x|U\+)', caseSensitive: false), '');

  List<List<int>> ranges;
  switch (category) {
    case 'latin-1':
      ranges = [[0x00A0, 0x00FF]];
    case 'greek':
      ranges = [[0x0370, 0x03FF]];
    case 'cyrillic':
      ranges = [[0x0400, 0x04FF]];
    case 'arabic':
      ranges = [[0x0600, 0x06FF]];
    case 'devanagari':
      ranges = [[0x0900, 0x097F]];
    case 'bengali':
      ranges = [[0x0980, 0x09FF]];
    case 'hiragana':
      ranges = [[0x3040, 0x309F]];
    case 'katakana':
      ranges = [[0x30A0, 0x30FF]];
    case 'symbols':
      ranges = [[0x2190, 0x21FF], [0x2600, 0x26FF], [0x2700, 0x27BF]];
    case 'emoji':
      ranges = [[0x1F300, 0x1F3FF], [0x1F600, 0x1F64F], [0x1F900, 0x1F9FF]];
    case 'all':
      ranges = [[0x0020, 0x007E], [0x00A0, 0x00FF], [0x0370, 0x03FF], [0x0400, 0x04FF], [0x2190, 0x21FF]];
    default:
      ranges = [[0x0020, 0x007E]];
  }
  if (startHex.isNotEmpty) {
    final s = int.tryParse(startHex, radix: 16) ?? 0x20;
    final e = endHex.isNotEmpty ? int.tryParse(endHex, radix: 16) ?? math.min(0x10FFFF, s + 260) : math.min(0x10FFFF, s + 260);
    ranges = [[math.min(s, e), math.max(s, e)]];
  }
  final entries = <String>[];
  final chars = <String>[];
  var truncated = false;
  outer:
  for (final r in ranges) {
    for (var cp = r[0]; cp <= r[1]; cp++) {
      if (cp >= 0xD800 && cp <= 0xDFFF) continue;
      if (cp == 0x7F) continue;
      final ch = String.fromCharCode(cp);
      final hex = 'U+${cp.toRadixString(16).toUpperCase().padLeft(4, '0')}';
      if (search.isNotEmpty && !ch.toLowerCase().contains(search) && !hex.toLowerCase().contains(search)) {
        continue;
      }
      entries.add('$hex  $ch');
      chars.add(ch);
      if (entries.length >= 512) {
        truncated = true;
        break outer;
      }
    }
  }
  return TptResult(
    output: entries.join('\n'),
    detail: '${entries.length} glyph${entries.length == 1 ? '' : 's'} shown${truncated ? ' (first 512)' : ''}.',
    preview: TptPreview(kind: 'swatches', colors: const [], data: {'glyphs': chars}),
    meta: {'count': entries.length, 'glyphs': chars},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsGlyphBrowser() => [
        _choice('category', 'Block',
            'basic-latin|latin-1|greek|cyrillic|arabic|devanagari|bengali|hiragana|katakana|symbols|emoji|all',
            def: 'basic-latin'),
        _txt('search', 'Search glyph'),
        _txt('start', 'Custom start hex', def: '', hint: 'e.g. 2600'),
        _txt('end', 'Custom end hex', def: ''),
      ];
