part of '../../text_processing_toolkit_service.dart';

/// Unicode Cleaner — tool implementation (unicode-cleaner).

String _advTransliterate(String s) {
  var out = unorm.nfkd(s);
  const map = {
    'ß': 'ss', 'ẞ': 'SS', 'æ': 'ae', 'Æ': 'AE', 'œ': 'oe', 'Œ': 'OE',
    'ø': 'o', 'Ø': 'O', 'ð': 'd', 'Ð': 'D', 'þ': 'th', 'Þ': 'Th',
    'ł': 'l', 'Ł': 'L', 'đ': 'd', 'Đ': 'D', 'ı': 'i', 'ŋ': 'n',
    '”': '"', '“': '"', '„': '"', '«': '"', '»': '"', '’': "'", '‘': "'",
    '‚': "'", '‹': "'", '›': "'", '—': '-', '–': '-', '―': '-',
    '…': '...', '•': '*', '·': '.', ' ': ' ', ' ': ' ',
    '€': 'EUR', '£': 'GBP', '¥': 'JPY', '©': '(c)', '®': '(r)', '™': '(tm)',
    '°': 'deg', '±': '+-', '×': 'x', '÷': '/',
  };
  map.forEach((k, val) => out = out.replaceAll(k, val));
  out = out.replaceAll(RegExp(r'[\u0300-\u036F]'), '');
  return out;
}

TptResult _advUnicodeCleaner(Map<String, dynamic> v) {
  var input = _s(v, 'input');
  final form = _s(v, 'form', 'NFC');
  final smart = _b(v, 'smart', true);
  final translit = _b(v, 'translit');
  final stripInvis = _b(v, 'stripInvis', true);
  var out = input;
  if (smart) {
    out = out
        .replaceAll('“', '"').replaceAll('”', '"').replaceAll('„', '"')
        .replaceAll('«', '"').replaceAll('»', '"')
        .replaceAll('‘', "'").replaceAll('’', "'").replaceAll('‚', "'")
        .replaceAll('‹', "'").replaceAll('›', "'")
        .replaceAll('—', '--').replaceAll('–', '-')
        .replaceAll('…', '...');
  }
  if (translit) out = _advTransliterate(out);
  out = switch (form) {
    'NFD' => unorm.nfd(out),
    'NFKD' => unorm.nfkd(out),
    'NFKC' => unorm.nfkc(out),
    _ => unorm.nfc(out),
  };
  if (stripInvis) {
    out = String.fromCharCodes(
      out.runes.where((cp) => !_advIsInvisible(cp, true)),
    );
  }
  final removed = input.runes.length - out.runes.length;
  return TptResult(
    output: out,
    detail: 'Normalized to $form${translit ? ' with ASCII transliteration' : ''}${smart ? ', smart punctuation fixed' : ''}${stripInvis ? ', invisible characters stripped' : ''} (${removed >= 0 ? removed : 0} character${removed == 1 ? '' : 's'} net removed).',
    meta: {'form': form, 'lengthBefore': input.runes.length, 'lengthAfter': out.runes.length},
  );
}

// ── Emoji clusters ───────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsUnicodeCleaner() => [
        _mult('input', 'Input',
            def: 'Café — “smart” quotes. naïve résumé\u200B'),
        _choice('form', 'Normalization form', 'NFC|NFD|NFKC|NFKD', def: 'NFC'),
        _bool('translit', 'Transliterate accents to ASCII'),
        _bool('smart', 'Replace smart punctuation', def: true),
        _bool('stripInvis', 'Strip invisible characters', def: true),
      ];
