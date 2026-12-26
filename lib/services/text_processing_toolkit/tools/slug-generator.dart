part of '../../text_processing_toolkit_service.dart';

/// Slug Generator — tool implementation (slug-generator).

String _tptFoldAscii(String input) {
  var s = input
      .replaceAll('ß', 'ss')
      .replaceAll('ẞ', 'SS')
      .replaceAll('æ', 'ae')
      .replaceAll('Æ', 'AE')
      .replaceAll('œ', 'oe')
      .replaceAll('Œ', 'OE')
      .replaceAll('ø', 'o')
      .replaceAll('Ø', 'O')
      .replaceAll('ł', 'l')
      .replaceAll('Ł', 'L')
      .replaceAll('đ', 'd')
      .replaceAll('Đ', 'D')
      .replaceAll('ð', 'd')
      .replaceAll('Ð', 'D')
      .replaceAll('þ', 'th')
      .replaceAll('Þ', 'Th');
  // Letters NFD cannot decompose (o-stroke, barred l/d, eth, thorn, dotless i).
  const folded = {
    '\u00F8': 'o', '\u00D8': 'O', '\u0142': 'l', '\u0141': 'L',
    '\u0111': 'd', '\u0110': 'D', '\u00F0': 'd', '\u00D0': 'D',
    '\u00FE': 'th', '\u00DE': 'Th', '\u0131': 'i', '\u00E6': 'ae',
    '\u00C6': 'AE', '\u0153': 'oe', '\u0152': 'OE', '\u00DF': 'ss',
  };
  folded.forEach((k, val) => s = s.replaceAll(k, val));
  s = unorm.nfd(s);
  s = s.replaceAll(RegExp(r'[\u0300-\u036f]'), '');
  return s;
}

TptResult _tptSlugGenerator(Map<String, dynamic> v) {
  final raw = _s(v, 'input');
  final sep = _s(v, 'sep', '-');
  var slug = _tptFoldAscii(raw).toLowerCase();
  slug = slug.replaceAll(RegExp(r'[^a-z0-9]+'), sep);
  if (sep.isNotEmpty) {
    slug = slug.replaceAll(RegExp('^${_escapeRegExp(sep)}+|${_escapeRegExp(sep)}+\$'), '');
  }
  return TptResult(
    output: slug,
    detail: slug.isEmpty ? 'Nothing slugifiable in the input.' : 'Slug generated with "$sep" separator.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsSlugGenerator() => [
        _mult('input', 'Text', def: 'Hello, World! Café & Résumé'),
        _choice('sep', 'Separator', '-|_|.|~', def: '-'),
      ];
