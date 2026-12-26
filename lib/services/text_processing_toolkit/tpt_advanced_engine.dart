part of '../text_processing_toolkit_service.dart';

/// Advanced text tools: invisible characters, Unicode cleaning/inspection,
/// emoji management, ASCII banners, classical ciphers, lorem ipsum and
/// random picking.
TptResult? _runTptAdvancedTool(String slug, Map<String, dynamic> v) {
  switch (slug) {
    case 'invisible-char-detector':
      return _advInvisible(v);
    case 'unicode-cleaner':
      return _advUnicodeCleaner(v);
    case 'emoji-manager':
      return _advEmojiManager(v);
    case 'ascii-banner':
      return _advAsciiBanner(v);
    case 'char-frequency':
      return _advCharFrequency(v);
    case 'cipher':
      return _advCipherTool(v);
    case 'lorem-ipsum':
      return _advLoremIpsum(v);
    case 'random-picker':
      return _advRandomPicker(v);
    case 'unicode-inspector':
      return _advUnicodeInspector(v);
  }
  return null;
}

// ── Invisible character detector ─────────────────────────────────────────

const Map<int, String> _advInvisibleNames = {
  0x00AD: 'Soft hyphen',
  0x061C: 'Arabic letter mark',
  0x180E: 'Mongolian vowel separator',
  0x200B: 'Zero-width space',
  0x200C: 'Zero-width non-joiner',
  0x200D: 'Zero-width joiner',
  0x200E: 'Left-to-right mark',
  0x200F: 'Right-to-left mark',
  0x202A: 'LRE (bidi embed)',
  0x202B: 'RLE (bidi embed)',
  0x202C: 'PDF (bidi)',
  0x202D: 'LRO (bidi override)',
  0x202E: 'RLO (bidi override)',
  0x2060: 'Word joiner',
  0x2061: 'Function application',
  0x2062: 'Invisible times',
  0x2063: 'Invisible separator',
  0x2064: 'Invisible plus',
  0x2066: 'LRI (bidi isolate)',
  0x2067: 'RLI (bidi isolate)',
  0x2068: 'FSI (bidi isolate)',
  0x2069: 'PDI (bidi isolate)',
  0xFEFF: 'BOM / zero-width NBSP',
  0xFFF9: 'Interlinear annotation anchor',
  0xFFFA: 'Interlinear annotation separator',
  0xFFFB: 'Interlinear annotation terminator',
};

bool _advIsInvisible(int cp, bool includeNbsp) {
  if (cp == 0x00A0) return includeNbsp;
  return _advInvisibleNames.containsKey(cp) ||
      cp == 0x034F ||
      (cp >= 0xFE00 && cp <= 0xFE0F && cp != 0xFE0F && cp != 0x20E3);
}

TptResult _advInvisible(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final includeNbsp = _b(v, 'removeNbsp', true);
  final runes = input.runes.toList();
  final counts = <int, int>{};
  final positions = <int, List<int>>{};
  for (var i = 0; i < runes.length; i++) {
    final cp = runes[i];
    if (_advIsInvisible(cp, includeNbsp)) {
      counts[cp] = (counts[cp] ?? 0) + 1;
      (positions[cp] ??= []).add(i);
    }
  }
  final total = counts.values.fold<int>(0, (a, b) => a + b);
  final cleaned = String.fromCharCodes(
    runes.where((cp) => !_advIsInvisible(cp, includeNbsp)),
  );
  final sb = StringBuffer();
  sb.writeln('INVISIBLE CHARACTER REPORT');
  sb.writeln('─' * 56);
  sb.writeln('Scanned ${runes.length} character${runes.length == 1 ? '' : 's'} — found $total invisible character${total == 1 ? '' : 's'}.');
  sb.writeln('');
  if (total == 0) {
    sb.writeln('No invisible characters found.');
  } else {
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final e in entries) {
      final cp = e.key;
      final name = cp == 0x00A0
          ? 'No-break space (NBSP)'
          : (_advInvisibleNames[cp] ?? 'Invisible / format character');
      final pos = positions[cp]!.take(12).join(', ');
      sb.writeln('U+${cp.toRadixString(16).toUpperCase().padLeft(4, '0')}  ${name.padRight(34)} ×${e.value}  at rune positions: $pos${positions[cp]!.length > 12 ? ', …' : ''}');
    }
  }
  sb.writeln('');
  sb.writeln('CLEANED TEXT (invisible characters removed):');
  sb.writeln('─' * 56);
  sb.writeln(cleaned.isEmpty ? '(empty)' : cleaned);
  return TptResult(
    output: sb.toString().trimRight(),
    detail: total == 0
        ? 'No invisible characters detected.'
        : 'Found $total invisible character${total == 1 ? '' : 's'} across ${counts.length} type${counts.length == 1 ? '' : 's'}; cleaned text provided.',
    meta: {
      'total': total,
      'types': counts.length,
      'cleaned': cleaned,
      for (final e in counts.entries) 'U+${e.key.toRadixString(16).toUpperCase()}': e.value,
    },
  );
}

// ── Unicode cleaner ──────────────────────────────────────────────────────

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

List<String> _advEmojiClusters(String text) {
  final runes = text.runes.toList();
  final out = <String>[];
  var i = 0;
  bool isBase(int cp) =>
      (cp >= 0x1F000 && cp <= 0x1FAFF) ||
      (cp >= 0x2600 && cp <= 0x27BF) ||
      (cp >= 0x2300 && cp <= 0x23FF) ||
      (cp >= 0x2B00 && cp <= 0x2BFF) ||
      cp == 0x3030 || cp == 0x303D || cp == 0x3297 || cp == 0x3299;
  bool isSkinTone(int cp) => cp >= 0x1F3FB && cp <= 0x1F3FF;
  while (i < runes.length) {
    final cp = runes[i];
    if (cp >= 0x1F1E6 && cp <= 0x1F1FF) {
      if (i + 1 < runes.length && runes[i + 1] >= 0x1F1E6 && runes[i + 1] <= 0x1F1FF) {
        out.add(String.fromCharCodes([cp, runes[i + 1]]));
        i += 2;
      } else {
        out.add(String.fromCharCode(cp));
        i++;
      }
      continue;
    }
    if (isBase(cp) || (cp >= 0x23 && cp <= 0x39) || cp == 0x2A || cp == 0x23) {
      var j = i + 1;
      if (j < runes.length && isSkinTone(runes[j])) j++;
      if (j < runes.length && runes[j] == 0xFE0F) j++;
      if (j < runes.length && runes[j] == 0x20E3) j++;
      while (j < runes.length && runes[j] == 0x200D) {
        j++;
        if (j < runes.length) j++;
        if (j < runes.length && isSkinTone(runes[j])) j++;
        if (j < runes.length && runes[j] == 0xFE0F) j++;
      }
      final cluster = String.fromCharCodes(runes.sublist(i, j));
      if (cluster.runes.any(_isEmojiCodepoint) || j > i + 1) out.add(cluster);
      i = j;
      continue;
    }
    i++;
  }
  return out;
}

TptResult _advEmojiManager(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'detect');
  final replacement = _s(v, 'replacement');
  final target = _s(v, 'targetEmoji').trim();
  final clusters = _advEmojiClusters(input);
  switch (mode) {
    case 'remove':
      var out = input;
      for (final c in clusters.toSet()) {
        out = out.replaceAll(c, '');
      }
      return TptResult(
        output: out,
        detail: 'Removed ${clusters.length} emoji occurrence${clusters.length == 1 ? '' : 's'}.',
        meta: {'count': clusters.length},
      );
    case 'replace':
      var out = target.isEmpty ? input : input.split(target).join(replacement);
      if (target.isEmpty) {
        for (final c in clusters.toSet()) {
          out = out.replaceAll(c, replacement);
        }
      }
      return TptResult(
        output: out,
        detail: target.isEmpty
            ? 'Replaced emojis with "${replacement.isEmpty ? '(nothing)' : replacement}".'
            : 'Replaced "$target" with "${replacement.isEmpty ? '(nothing)' : replacement}".',
        meta: {'count': clusters.length},
      );
    case 'extract':
      final seen = <String>{};
      final unique = <String>[];
      for (final c in clusters) {
        if (seen.add(c)) unique.add(c);
      }
      return TptResult(
        output: unique.join(' '),
        detail: 'Extracted ${unique.length} unique emoji${unique.length == 1 ? '' : 's'} (${clusters.length} total occurrences).',
        meta: {'count': clusters.length, 'unique': unique.length, 'emojis': unique},
      );
    default:
      final counts = <String, int>{};
      for (final c in clusters) {
        counts[c] = (counts[c] ?? 0) + 1;
      }
      final sb = StringBuffer();
      if (counts.isEmpty) {
        sb.writeln('No emojis detected in the text.');
      } else {
        sb.writeln('EMOJI DETECTION — ${clusters.length} emoji occurrence${clusters.length == 1 ? '' : 's'}, ${counts.length} unique:');
        sb.writeln('─' * 56);
        final entries = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        for (final e in entries) {
          sb.writeln('${e.key.padRight(8)} ×${e.value}');
        }
      }
      return TptResult(
        output: sb.toString().trimRight(),
        detail: counts.isEmpty
            ? 'No emojis found.'
            : '${clusters.length} emoji occurrence${clusters.length == 1 ? '' : 's'} (${counts.length} unique).',
        meta: {'count': clusters.length, 'unique': counts.length, 'emojis': counts},
      );
  }
}

// ── ASCII banner ─────────────────────────────────────────────────────────

const Map<String, List<String>> _advPixelFont = {
  'A': [' ### ', '#   #', '#####', '#   #', '#   #'],
  'B': ['#### ', '#   #', '#### ', '#   #', '#### '],
  'C': [' ####', '#    ', '#    ', '#    ', ' ####'],
  'D': ['###  ', '#  # ', '#   #', '#  # ', '###  '],
  'E': ['#####', '#    ', '#### ', '#    ', '#####'],
  'F': ['#####', '#    ', '#### ', '#    ', '#    '],
  'G': [' ####', '#    ', '#  ##', '#   #', ' ### '],
  'H': ['#   #', '#   #', '#####', '#   #', '#   #'],
  'I': ['###', ' # ', ' # ', ' # ', '###'],
  'J': ['  ###', '    #', '    #', '#   #', ' ### '],
  'K': ['#   #', '#  # ', '###  ', '#  # ', '#   #'],
  'L': ['#    ', '#    ', '#    ', '#    ', '#####'],
  'M': ['#   #', '## ##', '# # #', '#   #', '#   #'],
  'N': ['#   #', '##  #', '# # #', '#  ##', '#   #'],
  'O': [' ### ', '#   #', '#   #', '#   #', ' ### '],
  'P': ['#### ', '#   #', '#### ', '#    ', '#    '],
  'Q': [' ### ', '#   #', '#   #', '#  # ', ' ## #'],
  'R': ['#### ', '#   #', '#### ', '#  # ', '#   #'],
  'S': [' ####', '#    ', ' ### ', '    #', '#### '],
  'T': ['#####', '  #  ', '  #  ', '  #  ', '  #  '],
  'U': ['#   #', '#   #', '#   #', '#   #', ' ### '],
  'V': ['#   #', '#   #', '#   #', ' # # ', '  #  '],
  'W': ['#   #', '#   #', '# # #', '## ##', '#   #'],
  'X': ['#   #', ' # # ', '  #  ', ' # # ', '#   #'],
  'Y': ['#   #', ' # # ', '  #  ', '  #  ', '  #  '],
  'Z': ['#####', '   # ', '  #  ', ' #   ', '#####'],
  '0': [' ### ', '#  ##', '# ####', '##  # ', ' #### '],
  '1': ['  #  ', ' ##  ', '  #  ', '  #  ', ' ### '],
  '2': [' ### ', '#   #', '   # ', '  #  ', '#####'],
  '3': ['#####', '   # ', '  ## ', '   # ', '#####'],
  '4': ['   # ', '  ## ', ' # # ', '#####', '   # '],
  '5': ['#####', '#    ', '#### ', '    #', '#### '],
  '6': [' ### ', '#    ', '#### ', '#   #', ' ### '],
  '7': ['#####', '    #', '   # ', '  #  ', '  #  '],
  '8': [' ### ', '#   #', ' ### ', '#   #', ' ### '],
  '9': [' ### ', '#   #', ' ####', '    #', ' ### '],
  ' ': ['  ', '  ', '  ', '  ', '  '],
  '!': [' # ', ' # ', ' # ', '   ', ' # '],
  '?': [' ### ', '#   #', '   # ', '    ', '  #  '],
  '.': ['  ', '  ', '  ', '  ', '##'],
  ',': ['  ', '  ', '  ', '##', ' #'],
  '-': ['   ', '   ', '###', '   ', '   '],
  '+': ['   ', ' # ', '###', ' # ', '   '],
  '*': [' # ', '###', ' # ', '   ', '   '],
  '/': ['   #', '  # ', ' #  ', '#   ', '#   '],
  ':': ['  ', '##', '  ', '##', '  '],
  '&': ['## ', '# #', ' # ', '# #', '  #'],
  "'": [' # ', ' # ', '   ', '   ', '   '],
  '"': ['# #', '# #', '   ', '   ', '   '],
  '(': ['  #', ' # ', ' # ', ' # ', '  #'],
  ')': ['#  ', ' # ', ' # ', ' # ', '#  '],
};

TptResult _advAsciiBanner(Map<String, dynamic> v) {
  final input = _s(v, 'input', 'TPT').trim();
  final style = _s(v, 'font', 'standard');
  if (input.isEmpty) throw ArgumentError('Enter banner text.');
  if (input.runes.length > 40) throw ArgumentError('Banner text is limited to 40 characters.');
  final upper = input.toUpperCase();
  final rows = <String>[];
  for (var r = 0; r < 5; r++) {
    final sb = StringBuffer();
    for (final ch in upper.split('')) {
      final glyph = _advPixelFont[ch] ?? _advPixelFont['?']!;
      sb.write(glyph[r]);
      sb.write(style == 'small' ? ' ' : '  ');
    }
    var line = sb.toString().trimRight();
    if (style == 'block') {
      line = line.replaceAll('#', '██').replaceAll(' ', '  ');
    } else if (style == 'slant') {
      line = '${' ' * (4 - r)}$line';
    } else if (style == 'small') {
      line = line.split('').join();
    }
    rows.add(line);
  }
  return TptResult(
    output: rows.join('\n'),
    detail: 'ASCII banner "$input" in $style style.',
    meta: {'text': input, 'style': style},
  );
}

// ── Character frequency ──────────────────────────────────────────────────

TptResult _advCharFrequency(Map<String, dynamic> v) {
  final text = _s(v, 'text');
  final includeWs = _b(v, 'includeWhitespace');
  final counts = <int, int>{};
  var total = 0;
  for (final cp in text.runes) {
    if (!includeWs && (cp == 0x20 || cp == 0x09 || cp == 0x0A || cp == 0x0D)) {
      continue;
    }
    counts[cp] = (counts[cp] ?? 0) + 1;
    total++;
  }
  if (total == 0) throw ArgumentError('Text contains no characters to count.');
  final entries = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  final maxCount = entries.first.value;
  final sb = StringBuffer();
  sb.writeln('CHARACTER FREQUENCY ($total characters, ${entries.length} distinct)');
  sb.writeln('─' * 56);
  for (final e in entries) {
    final ch = String.fromCharCode(e.key);
    final display = e.key == 0x20
        ? '(space)'
        : e.key == 0x0A
            ? '(newline)'
            : e.key == 0x09
                ? '(tab)'
                : ch;
    final pct = (e.value / total * 100).toStringAsFixed(1);
    final barLen = (e.value / maxCount * 40).round().clamp(0, 40);
    sb.writeln('${display.padRight(10)} ${e.value.toString().padLeft(5)}  (${pct.padLeft(5)}%)  ${'█' * barLen}');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '$total character${total == 1 ? '' : 's'} counted across ${entries.length} distinct character${entries.length == 1 ? '' : 's'}.',
    meta: {
      'total': total,
      'distinct': entries.length,
      if (entries.isNotEmpty) 'mostFrequent': String.fromCharCode(entries.first.key),
      if (entries.isNotEmpty) 'mostFrequentCount': entries.first.value,
    },
  );
}

// ── Ciphers ──────────────────────────────────────────────────────────────

int _advMod(int a, int n) => ((a % n) + n) % n;

String _advShiftLetters(String s, int shift) {
  return s.replaceAllMapped(RegExp(r'[A-Za-z]'), (m) {
    final c = m[0]!;
    final base = c.codeUnitAt(0) >= 97 ? 97 : 65;
    final v = c.codeUnitAt(0) - base;
    return String.fromCharCode(base + _advMod(v + shift, 26));
  });
}

String _advAtbash(String s) => s.replaceAllMapped(RegExp(r'[A-Za-z]'), (m) {
      final c = m[0]!;
      final base = c.codeUnitAt(0) >= 97 ? 97 : 65;
      return String.fromCharCode(base + (25 - (c.codeUnitAt(0) - base)));
    });

String _advVigenere(String s, String key, bool decode) {
  final k = key.toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '');
  if (k.isEmpty) throw ArgumentError('A Vigenère key is required.');
  var ki = 0;
  return s.replaceAllMapped(RegExp(r'[A-Za-z]'), (m) {
    final c = m[0]!;
    final base = c.codeUnitAt(0) >= 97 ? 97 : 65;
    final shift = k.codeUnitAt(ki % k.length) - 65;
    ki++;
    final v = c.codeUnitAt(0) - base;
    return String.fromCharCode(base + _advMod(v + (decode ? -shift : shift), 26));
  });
}

int _advGcd(int a, int b) => b == 0 ? a.abs() : _advGcd(b, a % b);

String _advAffine(String s, int a, int b, bool decode) {
  a = _advMod(a, 26);
  b = _advMod(b, 26);
  if (_advGcd(a, 26) != 1) throw ArgumentError('Affine "a" must be coprime with 26 (one of 1,3,5,7,9,11,15,17,19,21,23,25).');
  int inv = 1;
  for (var i = 1; i < 26; i++) {
    if (_advMod(a * i, 26) == 1) {
      inv = i;
      break;
    }
  }
  return s.replaceAllMapped(RegExp(r'[A-Za-z]'), (m) {
    final c = m[0]!;
    final base = c.codeUnitAt(0) >= 97 ? 97 : 65;
    final v = c.codeUnitAt(0) - base;
    final out = decode ? _advMod(inv * (v - b), 26) : _advMod(a * v + b, 26);
    return String.fromCharCode(base + out);
  });
}

String _advRailFenceEncode(String s, int rails) {
  if (rails < 2) throw ArgumentError('Rail fence needs at least 2 rails.');
  final fence = List.generate(rails, (_) => StringBuffer());
  var rail = 0;
  var down = false;
  for (final ch in s.split('')) {
    fence[rail].write(ch);
    if (rail == 0) {
      down = true;
    } else if (rail == rails - 1) {
      down = false;
    }
    rail += down ? 1 : -1;
  }
  return fence.map((b) => b.toString()).join();
}

String _advRailFenceDecode(String s, int rails) {
  if (rails < 2) throw ArgumentError('Rail fence needs at least 2 rails.');
  final pattern = <int>[];
  var rail = 0;
  var down = false;
  for (var i = 0; i < s.length; i++) {
    pattern.add(rail);
    if (rail == 0) {
      down = true;
    } else if (rail == rails - 1) {
      down = false;
    }
    rail += down ? 1 : -1;
  }
  final counts = List.filled(rails, 0);
  for (final r in pattern) {
    counts[r]++;
  }
  final railsText = List.filled(rails, '');
  var idx = 0;
  for (var r = 0; r < rails; r++) {
    railsText[r] = s.substring(idx, idx + counts[r]);
    idx += counts[r];
  }
  final pos = List.filled(rails, 0);
  final sb = StringBuffer();
  for (final r in pattern) {
    sb.write(railsText[r][pos[r]++]);
  }
  return sb.toString();
}

String _advColumnar(String s, String key, bool decode) {
  final k = key.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (k.isEmpty) throw ArgumentError('A columnar transposition key is required.');
  final cols = k.length;
  final order = List.generate(cols, (i) => i)
    ..sort((a, b) {
      final c = k.codeUnitAt(a).compareTo(k.codeUnitAt(b));
      return c != 0 ? c : a.compareTo(b);
    });
  if (!decode) {
    final rows = (s.length / cols).ceil();
    final sb = StringBuffer();
    for (final col in order) {
      for (var r = 0; r < rows; r++) {
        final i = r * cols + col;
        if (i < s.length) sb.write(s[i]);
      }
    }
    return sb.toString();
  }
  final rows = (s.length / cols).ceil();
  final lastRowLen = s.length - (rows - 1) * cols;
  final colLens = List.generate(cols, (c) => c < lastRowLen ? rows : rows - 1);
  final colText = <int, String>{};
  var idx = 0;
  for (final col in order) {
    colText[col] = s.substring(idx, idx + colLens[col]);
    idx += colLens[col];
  }
  final gridPos = List.filled(cols, 0);
  final sb = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final col = i % cols;
    sb.write(colText[col]![gridPos[col]++]);
  }
  return sb.toString();
}

class _AdvPlayfair {
  final List<String> square = [];
  final Map<String, int> pos = {};
  _AdvPlayfair(String key) {
    final seen = <String>{};
    for (final ch in (key.toUpperCase().replaceAll('J', 'I')).split('')) {
      if (RegExp(r'^[A-Z]$').hasMatch(ch) && seen.add(ch)) square.add(ch);
    }
    for (final ch in 'ABCDEFGHIKLMNOPQRSTUVWXYZ'.split('')) {
      if (seen.add(ch)) square.add(ch);
    }
    for (var i = 0; i < square.length; i++) {
      pos[square[i]] = i;
    }
  }
  String _clean(String s) =>
      s.toUpperCase().replaceAll('J', 'I').replaceAll(RegExp(r'[^A-Z]'), '');
  List<String> _prep(String s) {
    final clean = _clean(s);
    final out = <String>[];
    var i = 0;
    while (i < clean.length) {
      final a = clean[i];
      String b;
      if (i + 1 >= clean.length) {
        b = 'X';
        i += 1;
      } else if (clean[i + 1] == a) {
        b = 'X';
        i += 1;
      } else {
        b = clean[i + 1];
        i += 2;
      }
      out.add('$a$b');
    }
    return out;
  }

  String _cryptPair(String pair, bool decode) {
    final a = pair[0], b = pair[1];
    final pa = pos[a]!, pb = pos[b]!;
    final ra = pa ~/ 5, ca = pa % 5, rb = pb ~/ 5, cb = pb % 5;
    String at(int r, int c) => square[_advMod(r, 5) * 5 + _advMod(c, 5)];
    if (ra == rb) {
      final d = decode ? -1 : 1;
      return '${at(ra, ca + d)}${at(rb, cb + d)}';
    }
    if (ca == cb) {
      final d = decode ? -1 : 1;
      return '${at(ra + d, ca)}${at(rb + d, cb)}';
    }
    return '${at(ra, cb)}${at(rb, ca)}';
  }

  String encode(String s) => _prep(s).map((p) => _cryptPair(p, false)).join();
  String decode(String s) {
    final pairs = <String>[];
    final clean = _clean(s);
    for (var i = 0; i + 1 < clean.length; i += 2) {
      pairs.add(clean.substring(i, i + 2));
    }
    var out = pairs.map((p) => _cryptPair(p, true)).join();
    out = out.replaceAllMapped(RegExp(r'([A-Z])X(?=[A-Z])'), (m) => m[1]!);
    if (out.endsWith('X')) out = out.substring(0, out.length - 1);
    return out;
  }
}

const Map<String, String> _advMorse = {
  'A': '.-', 'B': '-...', 'C': '-.-.', 'D': '-..', 'E': '.', 'F': '..-.',
  'G': '--.', 'H': '....', 'I': '..', 'J': '.---', 'K': '-.-', 'L': '.-..',
  'M': '--', 'N': '-.', 'O': '---', 'P': '.--.', 'Q': '--.-', 'R': '.-.',
  'S': '...', 'T': '-', 'U': '..-', 'V': '...-', 'W': '.--', 'X': '-..-',
  'Y': '-.--', 'Z': '--..', '0': '-----', '1': '.----', '2': '..---',
  '3': '...--', '4': '....-', '5': '.....', '6': '-....', '7': '--...',
  '8': '---..', '9': '----.', '.': '.-.-.-', ',': '--..--', '?': '..--..',
  "'": '.----.', '!': '-.-.--', '/': '-..-.', '(': '-.--.', ')': '-.--.-',
  '&': '.-...', ':': '---...', ';': '-.-.-.', '=': '-...-', '+': '.-.-.',
  '-': '-....-', '_': '..--.-', '"': '.-..-.', '\$': '...-..-',
  '@': '.--.-.',
};

String _advMorseEncode(String s) {
  final words = <String>[];
  for (final word in s.toUpperCase().split(RegExp(r'\s+'))) {
    if (word.isEmpty) continue;
    final letters = <String>[];
    for (final ch in word.split('')) {
      final code = _advMorse[ch];
      if (code != null) letters.add(code);
    }
    if (letters.isNotEmpty) words.add(letters.join(' '));
  }
  return words.join('   ');
}

String _advMorseDecode(String s) {
  final rev = <String, String>{};
  _advMorse.forEach((k, v) => rev[v] = k);
  final normalized = s.trim().replaceAll(RegExp(r'\s+'), ' ');
  final words = normalized.split('  ').where((w) => w.isNotEmpty);
  return words.map((word) {
    return word
        .split(' ')
        .map((code) => rev[code] ?? '�')
        .join();
  }).join(' ');
}

double _advEnglishScore(String s) {
  final lower = s.toLowerCase();
  var letters = 0;
  var vowels = 0;
  var spaces = 0;
  var printable = 0;
  for (final cp in s.runes) {
    if (cp >= 32 && cp < 127) printable++;
    if (cp == 32) spaces++;
    if ((cp >= 65 && cp <= 90) || (cp >= 97 && cp <= 122)) {
      letters++;
      if ('aeiouAEIOU'.contains(String.fromCharCode(cp))) vowels++;
    }
  }
  if (printable < s.runes.length * 0.8) return -1000;
  if (letters == 0) return -100;
  final vowelRatio = vowels / letters;
  var score = 0.0;
  if (vowelRatio > 0.25 && vowelRatio < 0.55) score += 10;
  if (s.contains(' ')) score += 5;
  if (spaces > 0 && spaces / letters > 0.08) score += 5;
  const common = ['the', 'and', 'ing', 'ion', 'ent', 'her', 'for', 'tha', 'nth', 'ere'];
  for (final w in common) {
    if (lower.contains(w)) score += 3;
  }
  score += math.min(letters, 30) / 10;
  return score;
}

TptResult _advCipherTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'manual');
  final cipher = _s(v, 'cipher', 'caesar');
  final direction = _s(v, 'direction', 'encode');
  final shift = _i(v, 'shift', 3);
  final key = _s(v, 'key', 'KEY');
  final affineA = _i(v, 'affineA', 5);
  final affineB = _i(v, 'affineB', 8);
  String apply(String s, bool decode) {
    switch (cipher) {
      case 'rot13':
        return _advShiftLetters(s, 13);
      case 'atbash':
        return _advAtbash(s);
      case 'vigenere':
        return _advVigenere(s, key, decode);
      case 'affine':
        return _advAffine(s, affineA, affineB, decode);
      case 'railfence':
        final rails = shift.clamp(2, 20);
        return decode ? _advRailFenceDecode(s, rails) : _advRailFenceEncode(s, rails);
      case 'columnar':
        return _advColumnar(s, key, decode);
      case 'playfair':
        final pf = _AdvPlayfair(key);
        return decode ? pf.decode(s) : pf.encode(s);
      case 'morse':
        return decode ? _advMorseDecode(s) : _advMorseEncode(s);
      case 'base64':
        return decode
            ? utf8.decode(_decodeBase64Any(s), allowMalformed: true)
            : base64.encode(utf8.encode(s));
      case 'hex':
        return decode
            ? utf8.decode(_hexToBytes(s), allowMalformed: true)
            : _bytesToHex(utf8.encode(s));
      case 'binary':
        if (decode) {
          final clean = s.replaceAll(RegExp(r'[^01]'), '');
          if (clean.length % 8 != 0) {
            throw ArgumentError('Invalid binary string: bit count must be a multiple of 8.');
          }
          final sb = StringBuffer();
          for (var i = 0; i < clean.length; i += 8) {
            sb.writeCharCode(int.parse(clean.substring(i, i + 8), radix: 2));
          }
          return sb.toString();
        }
        return utf8.encode(s).map((b) => b.toRadixString(2).padLeft(8, '0')).join(' ');
      case 'caesar':
      default:
        return _advShiftLetters(s, decode ? -shift : shift);
    }
  }

  if (mode == 'auto') {
    final decoded = apply(input, true);
    final encoded = apply(input, false);
    final ds = _advEnglishScore(decoded);
    final es = _advEnglishScore(encoded);
    final useDecode = ds >= es;
    return TptResult(
      output: useDecode ? decoded : encoded,
      detail: 'Auto-detect ($cipher): appears to be ${useDecode ? 'encoded' : 'plain'} text — ${useDecode ? 'decoded' : 'encoded'} it.',
      meta: {'cipher': cipher, 'direction': useDecode ? 'decode' : 'encode', 'auto': true},
    );
  }
  final decode = direction == 'decode';
  final out = apply(input, decode);
  return TptResult(
    output: out,
    detail: '$cipher ${decode ? 'decod' : 'encod'}ed with ${input.runes.length} character${input.runes.length == 1 ? '' : 's'}.',
    meta: {'cipher': cipher, 'direction': direction},
  );
}

// ── Lorem ipsum ──────────────────────────────────────────────────────────

const List<String> _advLoremWords = [
  'lorem', 'ipsum', 'dolor', 'sit', 'amet', 'consectetur', 'adipiscing',
  'elit', 'sed', 'do', 'eiusmod', 'tempor', 'incididunt', 'ut', 'labore',
  'et', 'dolore', 'magna', 'aliqua', 'enim', 'ad', 'minim', 'veniam',
  'quis', 'nostrud', 'exercitation', 'ullamco', 'laboris', 'nisi',
  'aliquip', 'ex', 'ea', 'commodo', 'consequat', 'duis', 'aute', 'irure',
  'in', 'reprehenderit', 'voluptate', 'velit', 'esse', 'cillum',
  'fugiat', 'nulla', 'pariatur', 'excepteur', 'sint', 'occaecat',
  'cupidatat', 'non', 'proident', 'sunt', 'culpa', 'qui', 'officia',
  'deserunt', 'mollit', 'anim', 'id', 'est', 'laborum', 'perspiciatis',
  'unde', 'omnis', 'iste', 'natus', 'error', 'voluptatem', 'accusantium',
  'doloremque', 'laudantium', 'totam', 'rem', 'aperiam', 'eaque', 'ipsa',
  'quae', 'ab', 'illo', 'inventore', 'veritatis', 'quasi', 'architecto',
  'beatae', 'vitae', 'dicta', 'explicabo', 'nemo', 'ipsam', 'quia',
  'voluptas', 'aspernatur', 'odit', 'aut', 'fugit', 'sed', 'quia',
  'consequuntur', 'magni', 'dolores', 'eos', 'ratione', 'sequi',
  'nesciunt', 'neque', 'porro', 'quisquam', 'facere', 'possumus',
  'omnis', 'voluptatem', 'quasi', 'arkitecto',
];

TptResult _advLoremIpsum(Map<String, dynamic> v) {
  final paragraphs = _i(v, 'paragraphs', 2).clamp(1, 50);
  var sMin = _i(v, 'sentencesMin', 3).clamp(1, 30);
  var sMax = _i(v, 'sentencesMax', 6).clamp(1, 40);
  if (sMax < sMin) sMax = sMin;
  var wMin = _i(v, 'wordsMin', 8).clamp(2, 40);
  var wMax = _i(v, 'wordsMax', 15).clamp(2, 60);
  if (wMax < wMin) wMax = wMin;
  final startLorem = _b(v, 'startWithLorem', true);
  final asHtml = _b(v, 'asHTML');
  final rnd = math.Random();
  final paras = <String>[];
  for (var p = 0; p < paragraphs; p++) {
    final sentenceCount = sMin + (sMax == sMin ? 0 : rnd.nextInt(sMax - sMin + 1));
    final sentences = <String>[];
    for (var sIdx = 0; sIdx < sentenceCount; sIdx++) {
      final wordCount = wMin + (wMax == wMin ? 0 : rnd.nextInt(wMax - wMin + 1));
      final words = <String>[];
      for (var w = 0; w < wordCount; w++) {
        words.add(_advLoremWords[rnd.nextInt(_advLoremWords.length)]);
      }
      var sentence = words.join(' ');
      sentence = '${sentence[0].toUpperCase()}${sentence.substring(1)}.';
      sentences.add(sentence);
    }
    var para = sentences.join(' ');
    if (startLorem && p == 0) {
      para = para.replaceFirst(
        RegExp(r'^[^.]*\.'),
        'Lorem ipsum dolor sit amet, consectetur adipiscing elit.',
      );
    }
    paras.add(asHtml ? '<p>$para</p>' : para);
  }
  final out = paras.join('\n\n');
  return TptResult(
    output: out,
    detail: 'Generated $paragraphs paragraph${paragraphs == 1 ? '' : 's'} of lorem ipsum${asHtml ? ' as HTML' : ''}.',
    meta: {'paragraphs': paragraphs, 'asHTML': asHtml},
  );
}

// ── Random picker ────────────────────────────────────────────────────────

TptResult _advRandomPicker(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  var count = _i(v, 'count', 1).clamp(1, 100);
  final unique = _b(v, 'unique', true);
  final items = input
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  if (items.isEmpty) throw ArgumentError('Enter at least one item (one per line).');
  final rnd = math.Random();
  final picked = <String>[];
  if (unique) {
    final pool = [...items]..shuffle(rnd);
    picked.addAll(pool.take(math.min(count, pool.length)));
  } else {
    for (var i = 0; i < count; i++) {
      picked.add(items[rnd.nextInt(items.length)]);
    }
  }
  return TptResult(
    output: picked.join('\n'),
    detail: 'Picked ${picked.length} of ${items.length} item${items.length == 1 ? '' : 's'}${unique ? ' (unique)' : ''}.',
    meta: {'picked': picked.length, 'total': items.length, 'unique': unique},
  );
}

// ── Unicode inspector ────────────────────────────────────────────────────

String _advUnicodeName(int cp) {
  if (cp < 0x20) return 'CONTROL';
  if (cp == 0x20) return 'SPACE';
  if (cp >= 0x21 && cp <= 0x7E) return 'ASCII PUNCTUATION/LETTER/DIGIT';
  if (cp >= 0xA0 && cp <= 0xFF) return 'LATIN-1 SUPPLEMENT';
  if (cp >= 0x100 && cp <= 0x17F) return 'LATIN EXTENDED-A';
  if (cp >= 0x180 && cp <= 0x24F) return 'LATIN EXTENDED-B / IPA';
  if (cp >= 0x250 && cp <= 0x2AF) return 'IPA EXTENSIONS';
  if (cp >= 0x370 && cp <= 0x3FF) return 'GREEK AND COPTIC';
  if (cp >= 0x400 && cp <= 0x4FF) return 'CYRILLIC';
  if (cp >= 0x590 && cp <= 0x5FF) return 'HEBREW';
  if (cp >= 0x600 && cp <= 0x6FF) return 'ARABIC';
  if (cp >= 0x900 && cp <= 0x97F) return 'DEVANAGARI';
  if (cp >= 0x3040 && cp <= 0x309F) return 'HIRAGANA';
  if (cp >= 0x30A0 && cp <= 0x30FF) return 'KATAKANA';
  if (cp >= 0x4E00 && cp <= 0x9FFF) return 'CJK UNIFIED IDEOGRAPH';
  if (cp >= 0xAC00 && cp <= 0xD7AF) return 'HANGUL SYLLABLE';
  if (cp >= 0x1F600 && cp <= 0x1F64F) return 'EMOTICONS';
  if (cp >= 0x1F300 && cp <= 0x1F5FF) return 'MISCELLANEOUS SYMBOLS AND PICTOGRAPHS';
  if (cp >= 0x1F680 && cp <= 0x1F6FF) return 'TRANSPORT AND MAP SYMBOLS';
  if (cp >= 0x1F900 && cp <= 0x1FAFF) return 'SUPPLEMENTAL SYMBOLS / EMOJI';
  if (cp >= 0x2600 && cp <= 0x26FF) return 'MISCELLANEOUS SYMBOLS';
  if (cp >= 0x2700 && cp <= 0x27BF) return 'DINGBATS';
  if (cp >= 0x2000 && cp <= 0x206F) return 'GENERAL PUNCTUATION';
  if (cp >= 0xFE00 && cp <= 0xFE0F) return 'VARIATION SELECTOR';
  if (cp == 0x200D) return 'ZERO WIDTH JOINER';
  if (cp == 0xFEFF) return 'ZERO WIDTH NO-BREAK SPACE';
  return 'Unicode character';
}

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
