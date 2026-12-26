part of '../text_processing_toolkit_service.dart';

/// Text, core, extractor and typography tools.
TptResult? _runTptTextTool(String slug, Map<String, dynamic> v) {
  switch (slug) {
    // ── Core Tools ────────────────────────────────────────────────────
    case 'text-tracker-remover':
      return _tptTextTrackerRemover(v);
    case 'text-repeater':
      return _tptTextRepeater(v);
    case 'symbol-tracker-multiplier':
      return _tptSymbolMultiplier(v);
    case 'symbol-filter-remove':
      return _tptSymbolFilterRemove(v);
    case 'global-text-formatter':
      return _tptGlobalTextFormatter(v);

    // ── Text Utilities ────────────────────────────────────────────────
    case 'case-converter':
      return _tptCaseConverter(v);
    case 'smart-replace':
      return _tptSmartReplace(v);
    case 'whitespace-cleaner':
      return _tptWhitespaceCleaner(v);
    case 'duplicate-remover':
      return _tptDuplicateRemover(v);
    case 'line-tools':
      return _tptLineTools(v);
    case 'text-compare':
      return _tptTextCompare(v);
    case 'find-replace':
      return _tptFindReplace(v);
    case 'remove-duplicate-lines':
      return _tptRemoveDuplicateLines(v);
    case 'reverse-text':
      return _tptReverseText(v);
    case 'sort-lines':
      return _tptSortLines(v);
    case 'text-statistics':
      return _tptTextStatistics(v);
    case 'word-frequency':
      return _tptWordFrequency(v);
    case 'word-wrap':
      return _tptWordWrap(v);
    case 'line-numbering':
      return _tptLineNumbering(v);
    case 'indent-tool':
      return _tptIndentTool(v);
    case 'prefix-suffix':
      return _tptPrefixSuffix(v);
    case 'string-obfuscator':
      return _tptStringObfuscator(v);
    case 'numeronym-generator':
      return _tptNumeronym(v);
    case 'regex-cheatsheet':
      return _tptRegexCheatsheet(v);
    case 'list-converter':
      return _tptListConverter(v);
    case 'selective-text-replacer':
      return _tptSelectiveTextReplacer(v);
    case 'font-explorer':
      return _tptFontExplorer(v);
    case 'glyph-browser':
      return _tptGlyphBrowser(v);
    case 'line-height-calc':
      return _tptLineHeightCalc(v);
    case 'paper-sizes':
      return _tptPaperSizes(v);
    case 'px-to-rem':
      return _tptPxToRem(v);
    case 'typography-calc':
      return _tptTypographyCalc(v);

    // ── Extractors ───────────────────────────────────────────────────
    case 'url-extractor':
    case 'email-extractor':
    case 'phone-extractor':
    case 'hashtag-extractor':
    case 'pattern-extractor':
      return _tptExtractor(slug, v);
  }
  return null;
}

// ── Core Tools ─────────────────────────────────────────────────────────────

TptResult _tptTextTrackerRemover(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final pattern = _s(v, 'pattern');
  if (pattern.isEmpty) return const TptResult(output: '', detail: 'Enter a word or pattern to remove.');
  final useRegex = _b(v, 'regex');
  final ignoreCase = _b(v, 'ignoreCase', true);
  final whole = _b(v, 'whole');
  final preserve = _b(v, 'preserveSpacing');
  final cleanup = _b(v, 'smartCleanup');

  late RegExp re;
  if (useRegex) {
    re = RegExp(pattern, caseSensitive: !ignoreCase);
  } else {
    var p = _escapeRegExp(pattern);
    if (whole) p = r'\b' + p + r'\b';
    re = RegExp(p, caseSensitive: !ignoreCase);
  }
  var count = 0;
  var out = input.replaceAllMapped(re, (m) {
    count++;
    if (preserve) {
      // Keep the removed region's layout (spaces for horizontal characters).
      return m[0]!.replaceAll(RegExp(r'[^\n]'), ' ');
    }
    return '';
  });
  if (cleanup) {
    if (!preserve) {
      out = out.replaceAll(RegExp(r'[ \t]{2,}'), ' ');
      out = out.replaceAll(RegExp(r' +([,.;:!?])'), r'$1');
    }
    out = out.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  }
  return TptResult(
    output: out,
    detail: count == 0
        ? 'No matches found for "$pattern".'
        : 'Removed $count occurrence${count == 1 ? '' : 's'} of "$pattern".',
    meta: {'removed': count},
  );
}

TptResult _tptTextRepeater(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final times = _i(v, 'times', 5).clamp(0, 100000);
  final mode = _s(v, 'mode', 'inline');
  final sepRaw = _s(v, 'sep', ' ');
  final randomSep = _b(v, 'randomSep');
  final prefix = _s(v, 'prefix');
  final suffix = _s(v, 'suffix');
  final numbered = _b(v, 'numbered');

  String unescape(String s) => s
      .replaceAll(r'\n', '\n')
      .replaceAll(r'\t', '\t')
      .replaceAll(r'\r', '\r');

  final sep = unescape(sepRaw);
  final parts = <String>[];
  for (var i = 0; i < times; i++) {
    var piece = '$prefix$input$suffix';
    if (numbered) {
      piece = '${i + 1}. $piece';
    }
    parts.add(piece);
  }
  String joiner;
  switch (mode) {
    case 'line-by-line':
      joiner = '\n';
    case 'paragraph':
      joiner = '\n\n';
    default:
      if (randomSep) {
        const variants = [' ', '  ', '\t', ' | ', ' · '];
        final rnd = math.Random(times + input.length);
        final sb = StringBuffer();
        for (var i = 0; i < parts.length; i++) {
          if (i > 0) sb.write(variants[rnd.nextInt(variants.length)]);
          sb.write(parts[i]);
        }
        return TptResult(output: sb.toString(), detail: 'Repeated $times times.');
      }
      joiner = sep;
  }
  return TptResult(
    output: parts.join(joiner),
    detail: 'Repeated $times time${times == 1 ? '' : 's'} in ${mode.replaceAll('-', ' ')} mode.',
  );
}

TptResult _tptSymbolMultiplier(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final symbols = _s(v, 'symbols', '!?.');
  final times = _i(v, 'times', 3).clamp(1, 100);
  final rangeOn = _b(v, 'lineRangeEnabled');
  final start = math.max(1, _i(v, 'lineStart', 1));
  final endRaw = _i(v, 'lineEnd', 0);

  if (symbols.isEmpty) return const TptResult(output: '', detail: 'Enter one or more symbols.');
  final symbolSet = symbols.runes.toSet();
  final lines = input.split('\n');
  final end = endRaw <= 0 ? lines.length : math.min(lines.length, endRaw);
  final out = <String>[];
  var affected = 0;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final inRange = !rangeOn || (i + 1 >= start && i + 1 <= end);
    if (!inRange) {
      out.add(line);
      continue;
    }
    final sb = StringBuffer();
    for (final r in line.runes) {
      if (symbolSet.contains(r)) {
        sb.write(String.fromCharCode(r) * times);
        affected++;
      } else {
        sb.writeCharCode(r);
      }
    }
    out.add(sb.toString());
  }
  return TptResult(
    output: out.join('\n'),
    detail: 'Multiplied $affected symbol${affected == 1 ? '' : 's'} ×$times.',
  );
}

TptResult _tptSymbolFilterRemove(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final symbols = _s(v, 'symbols', '#');
  final mode = _s(v, 'mode', 'keep');
  final matchAll = _b(v, 'matchAll');
  final emojiMode = _b(v, 'removeEmojiMode');
  final symSet = symbols.runes.toSet();
  bool isEmojiLine(String line) =>
      line.runes.any((r) => _isEmojiCodepoint(r));
  bool hasSym(String line) => line.runes.any(symSet.contains);
  bool hasSymbol(String line) =>
      emojiMode ? (isEmojiLine(line) || hasSym(line)) : hasSym(line);

  final lines = input.split('\n');
  final matching = mode == 'keep';
  final kept = <String>[];
  var removed = 0;
  for (final line in lines) {
    final chars = line.runes.map(String.fromCharCode).toList();
    bool hit;
    if (symbols.isEmpty) {
      hit = emojiMode ? isEmojiLine(line) : false;
    } else if (matchAll) {
      hit = chars.every((c) => symSet.contains(c.runes.first)) && chars.isNotEmpty;
    } else {
      hit = hasSymbol(line);
    }
    if (hit == matching) {
      kept.add(line);
    } else {
      removed++;
    }
  }
  return TptResult(
    output: kept.join('\n'),
    detail:
        'Kept ${kept.length} line${kept.length == 1 ? '' : 's'}, removed $removed.',
  );
}

// ── Unicode fancy formatter ────────────────────────────────────────────────

const Map<String, int> _scriptUpperExceptions = {
  'B': 0x212C, 'E': 0x2130, 'F': 0x2131, 'H': 0x210B, 'I': 0x2110,
  'L': 0x2112, 'M': 0x2133, 'R': 0x211B, 'e': 0x212F, 'g': 0x210A,
  'o': 0x2134,
};
const Map<String, int> _frakturUpperExceptions = {
  'C': 0x212D, 'H': 0x210C, 'I': 0x2111, 'R': 0x211C, 'Z': 0x2128,
};
const Map<String, int> _doubleStruckExceptions = {
  'C': 0x2102, 'H': 0x210D, 'N': 0x2115, 'P': 0x2119, 'Q': 0x211A,
  'R': 0x211D, 'Z': 0x2124,
};
const Map<String, String> _smallCapsMap = {
  'a': 'ᴀ', 'b': 'ʙ', 'c': 'ᴄ', 'd': 'ᴅ', 'e': 'ᴇ', 'f': 'ꜰ', 'g': 'ɢ',
  'h': 'ʜ', 'i': 'ɪ', 'j': 'ᴊ', 'k': 'ᴋ', 'l': 'ʟ', 'm': 'ᴍ', 'n': 'ɴ',
  'o': 'ᴏ', 'p': 'ᴘ', 'q': 'ǫ', 'r': 'ʀ', 's': 'ꜱ', 't': 'ᴛ', 'u': 'ᴜ',
  'v': 'ᴠ', 'w': 'ᴡ', 'x': 'x', 'y': 'ʏ', 'z': 'ᴢ',
};

String _fancyChar(String ch, String fmt) {
  final cp = ch.codeUnitAt(0);
  final isUpper = cp >= 0x41 && cp <= 0x5A;
  final isLower = cp >= 0x61 && cp <= 0x7A;
  final isDigit = cp >= 0x30 && cp <= 0x39;
  int? mapped;
  switch (fmt) {
    case 'bold':
      if (isUpper) mapped = 0x1D400 + (cp - 0x41);
      if (isLower) mapped = 0x1D41A + (cp - 0x61);
      if (isDigit) mapped = 0x1D7CE + (cp - 0x30);
    case 'italic':
      if (isUpper) mapped = 0x1D434 + (cp - 0x41);
      if (isLower) mapped = ch == 'h' ? 0x210E : 0x1D44E + (cp - 0x61);
    case 'bold-italic':
      if (isUpper) mapped = 0x1D468 + (cp - 0x41);
      if (isLower) mapped = 0x1D482 + (cp - 0x61);
    case 'monospace':
      if (isUpper) mapped = 0x1D670 + (cp - 0x41);
      if (isLower) mapped = 0x1D68A + (cp - 0x61);
      if (isDigit) mapped = 0x1D7F6 + (cp - 0x30);
    case 'sans':
      if (isUpper) mapped = 0x1D5A0 + (cp - 0x41);
      if (isLower) mapped = 0x1D5BA + (cp - 0x61);
      if (isDigit) mapped = 0x1D7E2 + (cp - 0x30);
    case 'script':
      if (_scriptUpperExceptions.containsKey(ch)) {
        mapped = _scriptUpperExceptions[ch];
      } else if (isUpper) {
        mapped = 0x1D49C + (cp - 0x41);
      } else if (isLower) {
        mapped = 0x1D4B6 + (cp - 0x61);
      }
    case 'fraktur':
      if (_frakturUpperExceptions.containsKey(ch)) {
        mapped = _frakturUpperExceptions[ch];
      } else if (isUpper) {
        mapped = 0x1D504 + (cp - 0x41);
      } else if (isLower) {
        mapped = 0x1D51E + (cp - 0x61);
      }
    case 'double-struck':
      if (_doubleStruckExceptions.containsKey(ch)) {
        mapped = _doubleStruckExceptions[ch];
      } else if (isUpper) {
        mapped = 0x1D538 + (cp - 0x41);
      } else if (isLower) {
        mapped = 0x1D552 + (cp - 0x61);
      } else if (isDigit) {
        mapped = 0x1D7D8 + (cp - 0x30);
      }
    case 'small-caps':
      final low = ch.toLowerCase();
      return _smallCapsMap[low] ?? ch;
    case 'underline':
      return ch == ' ' || ch == '\n' ? ch : '$ch\u0332';
    case 'strikethrough':
      return ch == ' ' || ch == '\n' ? ch : '$ch\u0336';
  }
  return mapped == null ? ch : String.fromCharCode(mapped);
}

String _applyFancy(String s, String fmt) {
  switch (fmt) {
    case 'upper':
      return s.toUpperCase();
    case 'lower':
      return s.toLowerCase();
    case 'title':
      return _titleCase(s);
    case 'sentence':
      final t = s.trim().toLowerCase();
      if (t.isEmpty) return t;
      return '${t[0].toUpperCase()}${t.substring(1)}';
  }
  final sb = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    sb.write(_fancyChar(ch, fmt));
  }
  return sb.toString();
}

TptResult _tptGlobalTextFormatter(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final fmt = _s(v, 'fmt', 'bold');
  final target = _s(v, 'target');
  final matchCase = _b(v, 'matchCase');
  final whole = _b(v, 'whole');

  if (fmt == 'underline' || fmt == 'strikethrough') {
    // handled by _applyFancy
  }
  if (target.isEmpty) {
    return TptResult(
      output: _applyFancy(input, fmt),
      detail: 'Applied ${fmt.replaceAll('-', ' ')} formatting.',
    );
  }
  var pattern = _escapeRegExp(target);
  if (whole) pattern = r'\b$pattern\b';
  final re = RegExp(pattern, caseSensitive: matchCase);
  var count = 0;
  final out = input.replaceAllMapped(re, (m) {
    count++;
    return _applyFancy(m[0]!, fmt);
  });
  return TptResult(
    output: out,
    detail: 'Formatted $count match${count == 1 ? '' : 'es'} of "$target".',
  );
}

// ── Text Utilities ─────────────────────────────────────────────────────────

TptResult _tptCaseConverter(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'upper');
  final words = _splitWords(input);
  final lower = words.map((w) => w.toLowerCase()).toList();
  String cap(String w) =>
      w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}';
  String out;
  switch (mode) {
    case 'lower':
      out = input.toLowerCase();
    case 'title':
      out = _titleCase(input);
    case 'sentence':
      final t = input.trim().toLowerCase();
      out = t.isEmpty ? '' : '${t[0].toUpperCase()}${t.substring(1)}';
    case 'camel':
      out = words.isEmpty
          ? ''
          : lower.first + words.skip(1).map(cap).join();
    case 'pascal':
      out = words.map(cap).join();
    case 'snake':
      out = lower.join('_');
    case 'kebab':
      out = lower.join('-');
    case 'constant':
      out = lower.join('_').toUpperCase();
    case 'dot':
      out = lower.join('.');
    case 'path':
      out = '/${lower.join('/')}';
    case 'header':
      out = words.map(cap).join('-');
    case 'no':
      out = lower.join();
    case 'alternate':
      final sb = StringBuffer();
      var upper = true;
      for (final ch in input.split('')) {
        if (RegExp(r'[A-Za-z]').hasMatch(ch)) {
          sb.write(upper ? ch.toUpperCase() : ch.toLowerCase());
          upper = !upper;
        } else {
          sb.write(ch);
        }
      }
      out = sb.toString();
    case 'inverse':
      out = input
          .split('')
          .map((c) => c == c.toUpperCase() ? c.toLowerCase() : c.toUpperCase())
          .join();
    case 'mocking':
      final sb = StringBuffer();
      var upper = true;
      for (final ch in input.split('')) {
        if (RegExp(r'[A-Za-z]').hasMatch(ch)) {
          sb.write(upper ? ch.toLowerCase() : ch.toUpperCase());
          upper = !upper;
        } else {
          sb.write(ch);
        }
      }
      out = sb.toString();
    default:
      out = input.toUpperCase();
  }
  var label = mode;
  switch (mode) {
    case 'alternate':
      label = 'aLtErNaTiNg CaSe';
    case 'mocking':
      label = 'mOcKiNg SpOnGeBoB cAsE';
    case 'no':
      label = 'no separator';
  }
  return TptResult(output: out, detail: 'Converted to ${label.replaceAll('-', ' ')} case.');
}

List<MapEntry<String, String>> _tptReplacePairs(String raw) {
  final out = <MapEntry<String, String>>[];
  for (final line in raw.split('\n')) {
    if (line.trim().isEmpty) continue;
    final idx = line.indexOf('=>');
    if (idx < 0) {
      final tab = line.indexOf('->');
      if (tab < 0) continue;
      out.add(MapEntry(line.substring(0, tab), line.substring(tab + 2)));
    } else {
      out.add(MapEntry(line.substring(0, idx), line.substring(idx + 2)));
    }
  }
  return out;
}

TptResult _tptSmartReplace(Map<String, dynamic> v) {
  var input = _s(v, 'input');
  final pairs = _tptReplacePairs(_s(v, 'pairs'));
  final regex = _b(v, 'regex');
  final ci = _b(v, 'caseInsensitive', true);
  final whole = _b(v, 'whole');
  if (pairs.isEmpty) return TptResult(output: input, detail: 'No replacement pairs supplied.');
  var total = 0;
  for (final p in pairs) {
    if (p.key.isEmpty) continue;
    late RegExp re;
    if (regex) {
      re = RegExp(p.key, caseSensitive: !ci);
    } else {
      var pat = _escapeRegExp(p.key);
      if (whole) pat = r'\b$pat\b';
      re = RegExp(pat, caseSensitive: !ci);
    }
    var n = 0;
    input = input.replaceAllMapped(re, (m) {
      n++;
      return p.value.replaceAllMapped(
          RegExp(r'\$(\d+)'), (g) => m.group(int.tryParse(g[1]!) ?? 0) ?? '');
    });
    total += n;
  }
  return TptResult(
    output: input,
    detail: 'Applied ${pairs.length} pair${pairs.length == 1 ? '' : 's'}, $total replacement${total == 1 ? '' : 's'}.',
  );
}

TptResult _tptWhitespaceCleaner(Map<String, dynamic> v) {
  var input = _s(v, 'input');
  if (_b(v, 'removeAllWhitespace')) {
    final out = input.replaceAll(RegExp(r'\s+'), '');
    return TptResult(
      output: out,
      detail: 'Removed all whitespace (${input.length - out.length} characters).',
    );
  }
  final tabs = _i(v, 'tabsToSpaces', 0).clamp(0, 16);
  if (tabs > 0) {
    input = input.replaceAll('\t', ' ' * tabs);
  }
  var lines = input.split('\n');
  if (_b(v, 'trimLines', true)) {
    lines = lines.map((l) => l.trim()).toList();
  }
  if (_b(v, 'collapseSpaces', true)) {
    lines = lines
        .map((l) => l
            .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
            .replaceAll(RegExp(r' +([,.;:!?])'), r'$1'))
        .toList();
  }
  if (_b(v, 'removeEmptyLines')) {
    lines = lines.where((l) => l.trim().isNotEmpty).toList();
  }
  var out = lines.join('\n');
  if (_b(v, 'trimAll', true)) out = out.trim();
  final before = input.length;
  return TptResult(
    output: out,
    detail: 'Cleaned whitespace (${before - out.length} characters removed).',
  );
}

TptResult _tptDuplicateRemover(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'lines');
  final ci = _b(v, 'ci', true);
  final trim = _b(v, 'trim', true);
  final keepBlank = _b(v, 'keepBlank');
  String keyOf(String s) {
    var x = trim ? s.trim() : s;
    if (ci) x = x.toLowerCase();
    return x;
  }

  if (mode == 'words') {
    final matches = RegExp(r'\S+').allMatches(input).toList();
    final seen = <String>{};
    final kept = <String>[];
    for (final m in matches) {
      final word = m[0]!;
      if (seen.add(keyOf(word))) kept.add(word);
    }
    return TptResult(
      output: kept.join(' '),
      detail: 'Removed ${matches.length - kept.length} duplicate word(s).',
    );
  }
  final seen = <String>{};
  final kept = <String>[];
  var removed = 0;
  for (final line in input.split('\n')) {
    if (line.trim().isEmpty) {
      if (keepBlank) kept.add(line);
      continue;
    }
    if (seen.add(keyOf(line))) {
      kept.add(line);
    } else {
      removed++;
    }
  }
  return TptResult(
    output: kept.join('\n'),
    detail: 'Removed $removed duplicate line${removed == 1 ? '' : 's'}.',
  );
}

List<String> _tptSortStrings(List<String> items, String mode,
    {bool ci = false}) {
  final copy = List<String>.from(items);
  int cmpText(String a, String b) {
    final x = ci ? a.toLowerCase() : a;
    final y = ci ? b.toLowerCase() : b;
    return x.compareTo(y);
  }

  double? numOf(String s) =>
      double.tryParse(s.trim().replaceAll(RegExp(r'[^0-9eE+\-.]'), ''));
  int cmpNum(String a, String b) {
    final x = numOf(a), y = numOf(b);
    if (x != null && y != null) return x.compareTo(y);
    if (x != null) return -1;
    if (y != null) return 1;
    return cmpText(a, b);
  }

  switch (mode) {
    case 'desc':
      copy.sort((a, b) => cmpText(b, a));
    case 'len-asc':
      copy.sort((a, b) => a.length != b.length ? a.length.compareTo(b.length) : cmpText(a, b));
    case 'len-desc':
      copy.sort((a, b) => a.length != b.length ? b.length.compareTo(a.length) : cmpText(a, b));
    case 'num-asc':
      copy.sort(cmpNum);
    case 'num-desc':
      copy.sort((a, b) => cmpNum(b, a));
    case 'shuffle':
      copy.shuffle(math.Random());
    default:
      copy.sort(cmpText);
  }
  return copy;
}

TptResult _tptLineTools(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'sort');
  final ci = _b(v, 'ci', true);
  final skipEmpty = _b(v, 'skipEmpty', true);
  final lines = input.split('\n').where((l) => !skipEmpty || l.trim().isNotEmpty).toList();
  if (mode == 'sort') {
    final sortMode = _s(v, 'sortMode', 'asc');
    final sorted = _tptSortStrings(lines, sortMode, ci: ci);
    return TptResult(output: sorted.join('\n'), detail: 'Sorted ${sorted.length} lines ($sortMode).');
  }
  if (mode == 'merge') {
    final sep = _s(v, 'sep', ', ').replaceAll(r'\n', '\n').replaceAll(r'\t', '\t');
    final trimmed = lines.map((l) => l.trim()).where((l) => !skipEmpty || l.isNotEmpty).toList();
    return TptResult(
      output: trimmed.join(sep),
      detail: 'Merged ${trimmed.length} lines using "$sep".',
    );
  }
  // split
  final delim = _s(v, 'delim', ',');
  final regex = _b(v, 'regex');
  final List<String> parts;
  if (delim.isEmpty) {
    parts = input.split('');
  } else if (regex) {
    parts = input.split(RegExp(delim));
  } else {
    parts = input.split(delim);
  }
  final cleaned = skipEmpty ? parts.map((p) => p.trim()).where((p) => p.isNotEmpty).toList() : parts;
  return TptResult(
    output: cleaned.join('\n'),
    detail: 'Split into ${cleaned.length} item${cleaned.length == 1 ? '' : 's'}.',
  );
}

List<MapEntry<String, String>> _tptDiffLcs(List<String> a, List<String> b) {
  final n = a.length, m = b.length;
  final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      dp[i][j] = a[i] == b[j]
          ? dp[i + 1][j + 1] + 1
          : math.max(dp[i + 1][j], dp[i][j + 1]);
    }
  }
  final out = <MapEntry<String, String>>[];
  var i = 0, j = 0;
  while (i < n && j < m) {
    if (a[i] == b[j]) {
      out.add(MapEntry(' ', a[i]));
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      out.add(MapEntry('-', a[i]));
      i++;
    } else {
      out.add(MapEntry('+', b[j]));
      j++;
    }
  }
  while (i < n) {
    out.add(MapEntry('-', a[i++]));
  }
  while (j < m) {
    out.add(MapEntry('+', b[j++]));
  }
  return out;
}

TptResult _tptTextCompare(Map<String, dynamic> v) {
  final aRaw = _s(v, 'a');
  final bRaw = _s(v, 'b');
  final mode = _s(v, 'mode', 'lines');
  List<String> tokenize(String s) => mode == 'words'
      ? RegExp(r'\S+').allMatches(s).map((m) => m[0]!).toList()
      : s.split('\n');
  final a = tokenize(aRaw), b = tokenize(bRaw);
  if (a.length + b.length > 4000) {
    // Avoid expensive quadratic memory on huge inputs: simple prefix/suffix.
    if (aRaw == bRaw) {
      return const TptResult(output: '  (identical)', detail: 'No differences.');
    }
    final sb = StringBuffer();
    for (final x in a) {
      sb.writeln('- $x');
    }
    for (final x in b) {
      sb.writeln('+ $x');
    }
    return TptResult(output: sb.toString().trimRight(), detail: 'Inputs differ.');
  }
  final diff = _tptDiffLcs(a, b);
  var added = 0, removed = 0, same = 0;
  final sb = StringBuffer();
  for (final d in diff) {
    if (d.key == '+') added++;
    if (d.key == '-') removed++;
    if (d.key == ' ') same++;
    sb.writeln('${d.key} ${d.value}');
  }
  final label = mode == 'words' ? 'words' : 'lines';
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '$added $label added, $removed removed, $same unchanged.',
    meta: {'added': added, 'removed': removed, 'unchanged': same},
  );
}

TptResult _tptFindReplace(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final find = _s(v, 'find');
  final replace = _s(v, 'replace');
  if (find.isEmpty) return TptResult(output: input, detail: 'Enter text to find.');
  final useRegex = _b(v, 'regex');
  final ci = _b(v, 'ci');
  final whole = _b(v, 'whole');
  late RegExp re;
  if (useRegex) {
    re = RegExp(find, caseSensitive: !ci);
  } else {
    var pat = _escapeRegExp(find);
    if (whole) pat = r'\b$pat\b';
    re = RegExp(pat, caseSensitive: !ci);
  }
  var count = 0;
  final out = input.replaceAllMapped(re, (m) {
    count++;
    return replace.replaceAllMapped(
        RegExp(r'\$(\d+)'), (g) => m.group(int.tryParse(g[1]!) ?? 0) ?? '');
  });
  return TptResult(
    output: out,
    detail: 'Replaced $count match${count == 1 ? '' : 'es'}.',
  );
}

TptResult _tptRemoveDuplicateLines(Map<String, dynamic> v) {
  return _tptDuplicateRemover({
    ...v,
    'mode': 'lines',
  });
}

TptResult _tptReverseText(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'chars');
  switch (mode) {
    case 'words':
      final parts = input.split(RegExp(r'(\s+)'));
      final words = <String>[], spaces = <String>[];
      for (final p in parts) {
        if (p.isEmpty) continue;
        if (RegExp(r'^\s+$').hasMatch(p)) {
          spaces.add(p);
        } else {
          words.add(p);
        }
      }
      final out = StringBuffer();
      for (var i = 0; i < words.length; i++) {
        out.write(words[words.length - 1 - i]);
        if (i < spaces.length) out.write(spaces[i]);
      }
      return TptResult(output: out.toString(), detail: 'Reversed word order (${words.length} words).');
    case 'lines':
      final lines = input.split('\n');
      return TptResult(output: lines.reversed.join('\n'), detail: 'Reversed ${lines.length} lines.');
    default:
      final runes = input.runes.toList().reversed;
      return TptResult(
        output: String.fromCharCodes(runes),
        detail: 'Reversed ${runes.length} characters.',
      );
  }
}

TptResult _tptSortLines(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'asc');
  final ci = _b(v, 'ci', true);
  final lines = input.split('\n');
  final sorted = _tptSortStrings(lines, mode, ci: ci);
  return TptResult(
    output: sorted.join('\n'),
    detail: 'Sorted ${sorted.length} lines by $mode.',
  );
}

TptResult _tptTextStatistics(Map<String, dynamic> v) {
  final text = _s(v, 'text');
  final words = _wordTokens(text);
  final chars = text.runes.length;
  final charsNoSpaces = text.replaceAll(RegExp(r'\s'), '').runes.length;
  final lines = text.isEmpty ? 0 : text.split('\n').length;
  final nonEmptyLines = text.split('\n').where((l) => l.trim().isNotEmpty).length;
  final sentences = RegExp(r'[^.!?]+[.!?]+|[^.!?]+$')
      .allMatches(text)
      .where((m) => m[0]!.trim().isNotEmpty)
      .length;
  final paragraphs = text.trim().isEmpty
      ? 0
      : text.trim().split(RegExp(r'\n\s*\n')).where((p) => p.trim().isNotEmpty).length;
  final lowerWords = words.map((w) => w.toLowerCase()).toList();
  final uniqueWords = lowerWords.toSet().length;
  final avgLen = words.isEmpty
      ? 0.0
      : words.map((w) => w.length).reduce((a, b) => a + b) / words.length;
  String longest = '';
  for (final w in words) {
    if (w.length > longest.length) longest = w;
  }
  final readMins = words.length / 200;
  final speakMins = words.length / 130;
  final linesOut = <String>[
    'Characters (with spaces): $chars',
    'Characters (no spaces):   $charsNoSpaces',
    'Words:                    ${words.length}',
    'Unique words:             $uniqueWords',
    'Sentences:                $sentences',
    'Paragraphs:               $paragraphs',
    'Lines:                    $lines ($nonEmptyLines non-empty)',
    'Average word length:      ${avgLen.toStringAsFixed(2)}',
    'Longest word:             ${longest.isEmpty ? '—' : '$longest (${longest.length})'}',
    'Reading time:             ${_tptDurationLabel(readMins)}',
    'Speaking time:            ${_tptDurationLabel(speakMins)}',
    'Whitespace characters:    ${text.replaceAll(RegExp(r'\S'), '').runes.length}',
  ];
  return TptResult(
    output: linesOut.join('\n'),
    detail: 'Text statistics calculated.',
    meta: {
      'characters': chars,
      'charactersNoSpaces': charsNoSpaces,
      'words': words.length,
      'uniqueWords': uniqueWords,
      'sentences': sentences,
      'paragraphs': paragraphs,
      'lines': lines,
    },
  );
}

String _tptDurationLabel(double minutes) {
  if (minutes <= 0) return '0s';
  final totalSec = (minutes * 60).round();
  if (totalSec < 60) return '$totalSec sec';
  final m = totalSec ~/ 60;
  final s = totalSec % 60;
  return s == 0 ? '$m min' : '$m min $s sec';
}

TptResult _tptWordFrequency(Map<String, dynamic> v) {
  final text = _s(v, 'text');
  final words = _wordTokens(text).map((w) => w.toLowerCase()).toList();
  final counts = <String, int>{};
  for (final w in words) {
    counts[w] = (counts[w] ?? 0) + 1;
  }
  final entries = counts.entries.toList()
    ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
  final maxC = entries.isEmpty ? 0 : entries.first.value;
  final sb = StringBuffer();
  sb.writeln('Total words: ${words.length}   Unique: ${entries.length}');
  sb.writeln('');
  for (final e in entries) {
    final barLen = maxC == 0 ? 0 : (e.value / maxC * 28).ceil();
    sb.writeln('${e.key.padRight(18)} ${e.value.toString().padLeft(4)}  ${'█' * barLen}');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${entries.length} unique word${entries.length == 1 ? '' : 's'} counted.',
  );
}

TptResult _tptWordWrap(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final width = _i(v, 'width', 40).clamp(1, 1000);
  final breakLong = _b(v, 'breakLong', true);
  final outLines = <String>[];
  for (final para in input.split('\n')) {
    if (para.trim().isEmpty) {
      outLines.add('');
      continue;
    }
    final words = para.trim().split(RegExp(r'\s+'));
    var cur = '';
    void flush() {
      if (cur.isNotEmpty) {
        outLines.add(cur);
        cur = '';
      }
    }

    for (var word in words) {
      if (breakLong) {
        while (word.length > width) {
          flush();
          outLines.add(word.substring(0, width));
          word = word.substring(width);
        }
      }
      if (cur.isEmpty) {
        cur = word;
      } else if (cur.length + 1 + word.length <= width) {
        cur = '$cur $word';
      } else {
        flush();
        cur = word;
      }
    }
    flush();
  }
  return TptResult(
    output: outLines.join('\n'),
    detail: 'Wrapped to $width characters per line (${outLines.length} lines).',
  );
}

TptResult _tptLineNumbering(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final start = _i(v, 'start', 1);
  final pad = _b(v, 'pad', true);
  final sep = _s(v, 'sep', '. ');
  final skipEmpty = _b(v, 'skipEmpty');
  final lines = input.split('\n');
  final valid = <int>[];
  for (var i = 0; i < lines.length; i++) {
    if (!skipEmpty || lines[i].isNotEmpty) valid.add(i);
  }
  final maxNum = start + math.max(0, valid.length - 1);
  final digits = maxNum.toString().length;
  final nums = <int, String>{};
  for (var i = 0; i < valid.length; i++) {
    final n = (start + i).toString();
    nums[valid[i]] = pad ? n.padLeft(digits) : n;
  }
  final out = <String>[];
  for (var i = 0; i < lines.length; i++) {
    if (nums.containsKey(i)) {
      out.add('${nums[i]}$sep${lines[i]}');
    } else {
      out.add(lines[i]);
    }
  }
  return TptResult(
    output: out.join('\n'),
    detail: 'Numbered ${valid.length} line${valid.length == 1 ? '' : 's'} starting at $start.',
  );
}

TptResult _tptIndentTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final prefix = _s(v, 'prefix', '  ');
  final mode = _s(v, 'mode', 'in');
  final lines = input.split('\n');
  List<String> out;
  if (mode == 'in') {
    out = lines.map((l) => l.isEmpty ? l : '$prefix$l').toList();
  } else {
    final unit = prefix.isEmpty ? '  ' : prefix;
    out = lines.map((l) {
      if (unit.trim().isEmpty) {
        final n = unit.length;
        var i = 0;
        while (i < n && i < l.length && (l[i] == ' ' || l[i] == '\t')) {
          i++;
        }
        return l.substring(i);
      }
      return l.startsWith(unit) ? l.substring(unit.length) : l;
    }).toList();
  }
  return TptResult(
    output: out.join('\n'),
    detail: mode == 'in' ? 'Indented ${lines.length} lines.' : 'Removed indentation from ${lines.length} lines.',
  );
}

TptResult _tptPrefixSuffix(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final prefix = _s(v, 'prefix');
  final suffix = _s(v, 'suffix');
  final skipEmpty = _b(v, 'skipEmpty', true);
  final lines = input.split('\n');
  final out = lines
      .map((l) => skipEmpty && l.trim().isEmpty ? l : '$prefix$l$suffix')
      .toList();
  return TptResult(
    output: out.join('\n'),
    detail: 'Added prefix/suffix to ${out.length} lines.',
  );
}

String _rot13(String s) {
  final sb = StringBuffer();
  for (final r in s.runes) {
    if (r >= 65 && r <= 90) {
      sb.writeCharCode(((r - 65 + 13) % 26) + 65);
    } else if (r >= 97 && r <= 122) {
      sb.writeCharCode(((r - 97 + 13) % 26) + 97);
    } else {
      sb.writeCharCode(r);
    }
  }
  return sb.toString();
}

TptResult _tptStringObfuscator(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'mask');
  final key = _s(v, 'xorKey', 'key');
  final keepFirst = _i(v, 'keepFirst', 4).clamp(0, 1000);
  final keepLast = _i(v, 'keepLast', 4).clamp(0, 1000);
  final keepSpace = _b(v, 'keepSpace', true);
  final replacement = _s(v, 'replacementChar', '*');
  final repChar = replacement.isEmpty ? '*' : replacement[0];

  switch (mode) {
    case 'base64enc':
      return TptResult(
        output: base64.encode(_textBytes(input)),
        detail: 'Base64 encoded ${input.length} characters.',
      );
    case 'base64dec':
      final decoded = _base64UrlDecode(input);
      return TptResult(output: decoded, detail: 'Base64 decoded ${decoded.length} characters.');
    case 'rot13':
      return TptResult(output: _rot13(input), detail: 'Applied ROT13.');
    case 'reverse':
      return TptResult(
        output: String.fromCharCodes(input.runes.toList().reversed),
        detail: 'Reversed ${input.runes.length} characters.',
      );
    case 'xor':
      final keyBytes = utf8.encode(key.isEmpty ? 'key' : key);
      final data = utf8.encode(input);
      final out = List<int>.generate(
        data.length,
        (i) => data[i] ^ keyBytes[i % keyBytes.length],
      );
      return TptResult(
        output: _bytesToHex(out),
        detail: 'XOR encoded with key "$key" (hex output).',
      );
    case 'hexenc':
      return TptResult(
        output: _bytesToHex(utf8.encode(input)),
        detail: 'Hex encoded ${input.length} characters.',
      );
    case 'hexdec':
      final bytes = _hexToBytes(input);
      return TptResult(
        output: _utf8Lossy(bytes),
        detail: 'Decoded ${bytes.length} hex byte${bytes.length == 1 ? '' : 's'}.',
      );
    default: // mask
      final runes = input.runes.map(String.fromCharCode).toList();
      final visible = <int>{};
      for (var i = 0; i < keepFirst && i < runes.length; i++) {
        visible.add(i);
      }
      for (var i = 0; i < keepLast && runes.length - 1 - i >= 0; i++) {
        visible.add(runes.length - 1 - i);
      }
      final sb = StringBuffer();
      var masked = 0;
      for (var i = 0; i < runes.length; i++) {
        final ch = runes[i];
        final isSpace = RegExp(r'\s').hasMatch(ch);
        if (visible.contains(i) || (keepSpace && isSpace)) {
          sb.write(ch);
        } else {
          sb.write(repChar);
          masked++;
        }
      }
      return TptResult(
        output: sb.toString(),
        detail: 'Masked $masked character${masked == 1 ? '' : 's'}.',
      );
  }
}

TptResult _tptNumeronym(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final firstLast = _b(v, 'firstLast', true);
  final count = _i(v, 'count', 0).clamp(0, 99);
  final custom = _s(v, 'custom');
  final words = input.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return const TptResult(output: '', detail: 'Enter one or more words.');
  final out = <String>[];
  for (final raw in words) {
    final clean = raw.replaceAll(RegExp(r'^[^A-Za-z0-9]+|[^A-Za-z0-9]+$'), '');
    if (clean.isEmpty) {
      out.add(raw);
      continue;
    }
    final n = clean.length;
    final first = clean[0];
    final last = clean[n - 1];
    final middle = n > 2 ? clean.substring(1, n - 1) : '';
    final removed = n > 2 ? n - 2 : 0;
    if (custom.isNotEmpty) {
      out.add(custom
          .replaceAll('{w}', clean)
          .replaceAll('{f}', first)
          .replaceAll('{l}', last)
          .replaceAll('{m}', middle)
          .replaceAll('{n}', '$removed')
          .replaceAll('{c}', '$n'));
      continue;
    }
    if (n <= 2) {
      out.add(clean);
    } else if (firstLast) {
      final numShown = count > 0 ? math.min(count, 99) : removed;
      out.add('$first$numShown$last');
    } else {
      out.add('$first$middle$last');
    }
  }
  return TptResult(
    output: out.join(' '),
    detail: 'Generated ${out.length} numeronym${out.length == 1 ? '' : 's'}.',
  );
}

const List<List<String>> _regexSheetRows = [
  ['.', 'Any single character (except newline by default)'],
  [r'\d', 'Any digit 0–9'],
  [r'\D', 'Any non-digit'],
  [r'\w', 'Word character: letter, digit or underscore'],
  [r'\W', 'Any non-word character'],
  [r'\s', 'Whitespace (space, tab, newline)'],
  [r'\S', 'Any non-whitespace character'],
  ['^', 'Start of string / line (with multiline)'],
  [r'$', 'End of string / line (with multiline)'],
  [r'\b', 'Word boundary'],
  [r'\B', 'Not a word boundary'],
  ['a*', 'Zero or more a (greedy)'],
  ['a+', 'One or more a (greedy)'],
  ['a?', 'Zero or one a'],
  ['a{3}', 'Exactly three a'],
  ['a{2,5}', 'Two to five a'],
  ['a{2,}', 'Two or more a'],
  ['a*?', 'Lazy (non-greedy) quantifier'],
  ['[abc]', 'Any one of a, b or c'],
  ['[^abc]', 'Any character except a, b, c'],
  ['[a-z]', 'Any character in range a–z'],
  ['(abc)', 'Capturing group (numbered)'],
  ['(?:abc)', 'Non-capturing group'],
  ['(?<name>abc)', 'Named capturing group'],
  [r'(?=abc)', 'Positive lookahead'],
  [r'(?!abc)', 'Negative lookahead'],
  [r'(?<=abc)', 'Positive lookbehind'],
  [r'(?<!abc)', 'Negative lookbehind'],
  ['a|b', 'Alternation: a or b'],
  [r'\1', 'Backreference to group 1'],
  ['i', 'Flag: case-insensitive'],
  ['m', 'Flag: multiline (anchors match per line)'],
  ['s', 'Flag: dotAll (. matches newlines)'],
  ['g', 'Flag: global (all matches)'],
  ['u', 'Flag: Unicode matching'],
  ['(?i)abc', 'Inline case-insensitive flag'],
];

TptResult _tptRegexCheatsheet(Map<String, dynamic> v) {
  final q = _s(v, 'search').trim().toLowerCase();
  final rows = _regexSheetRows
      .where((r) => q.isEmpty || r[0].toLowerCase().contains(q) || r[1].toLowerCase().contains(q))
      .toList();
  final sb = StringBuffer();
  sb.writeln('REGEX CHEATSHEET (${rows.length} entries)');
  sb.writeln('────────────────────────────────────────────');
  for (final r in rows) {
    sb.writeln('${r[0].padRight(16)} ${r[1]}');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${rows.length} regex token${rows.length == 1 ? '' : 's'} listed.',
  );
}

TptResult _tptListConverter(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final lower = _b(v, 'lowerCase');
  final trim = _b(v, 'trimItems', true);
  final dedupe = _b(v, 'removeDuplicates', true);
  final keepLines = _b(v, 'keepLineBreaks');
  final reverse = _b(v, 'reverseList');
  final sortMode = _s(v, 'sortList', 'none');
  final sep = _s(v, 'separator', ', ');
  final itemPrefix = _s(v, 'itemPrefix');
  final itemSuffix = _s(v, 'itemSuffix');
  final listPrefix = _s(v, 'listPrefix');
  final listSuffix = _s(v, 'listSuffix');

  List<String> parseItems(String s) {
    final out = <String>[];
    for (final line in s.split('\n')) {
      for (final part in line.split(RegExp(r'[,\u060C]'))) {
        var item = trim ? part.trim() : part;
        if (item.isEmpty) continue;
        if (lower) item = item.toLowerCase();
        out.add(item);
      }
    }
    return out;
  }

  var items = parseItems(input);
  if (dedupe) {
    final seen = <String>{};
    items = items.where((i) => seen.add(i)).toList();
  }
  if (reverse) items = items.reversed.toList();
  if (sortMode == 'asc') {
    items = _tptSortStrings(items, 'asc');
  } else if (sortMode == 'desc') {
    items = _tptSortStrings(items, 'desc');
  }
  final formatted = items.map((i) => '$itemPrefix$i$itemSuffix').toList();
  final body = keepLines ? formatted.join('\n') : formatted.join(sep);
  return TptResult(
    output: '$listPrefix$body$listSuffix',
    detail: 'Converted ${formatted.length} list item${formatted.length == 1 ? '' : 's'}.',
  );
}

TptResult _tptSelectiveTextReplacer(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final locks = _s(v, 'lockWords')
      .split(',')
      .map((e) => e.trim().toLowerCase())
      .where((e) => e.isNotEmpty)
      .toSet();
  final map = <String, String>{};
  for (final p in _tptReplacePairs(_s(v, 'replacements'))) {
    map[p.key.trim().toLowerCase()] = p.value.trim();
  }
  final tokens = RegExp(r"(\s+|[^\s]+)").allMatches(input).map((m) => m[0]!).toList();
  final out = StringBuffer();
  var replaced = 0, lockedCount = 0, unlocked = 0;
  for (final tok in tokens) {
    if (RegExp(r'^\s+$').hasMatch(tok)) {
      out.write(tok);
      continue;
    }
    final lower = tok.toLowerCase();
    if (locks.contains(lower)) {
      lockedCount++;
      out.write(tok);
      continue;
    }
    unlocked++;
    if (map.containsKey(lower)) {
      out.write(map[lower]!);
      replaced++;
    } else {
      out.write(tok);
    }
  }
  return TptResult(
    output: out.toString(),
    detail: 'Replaced $replaced word${replaced == 1 ? '' : 's'}; $lockedCount locked; $unlocked editable.',
  );
}

// ── Typography / font utilities ────────────────────────────────────────────

TptResult _tptFontExplorer(Map<String, dynamic> v) {
  final file = _f(v, 'font');
  final previewText = _s(v, 'previewText', 'The quick brown fox jumps over the lazy dog');
  final previewSize = _i(v, 'previewSize', 48).clamp(8, 200);
  if (file == null || file.bytes.isEmpty) {
    return TptResult(
      output: 'Choose a TrueType (.ttf) or OpenType (.otf) font file to inspect it.\n\n'
          'Preview text: $previewText\nPreview size: $previewSize px',
      detail: 'No font file selected.',
    );
  }
  final b = file.bytes;
  String kind = 'Unknown';
  if (b.length >= 4) {
    final sig = (b[0] << 24) | (b[1] << 16) | (b[2] << 8) | b[3];
    if (sig == 0x00010000) kind = 'TrueType (TTF)';
    if (sig == 0x4F54544F) kind = 'OpenType (OTF, CFF outlines)';
    if (sig == 0x74727565) kind = 'TrueType (Apple)';
    if (sig == 0x74746366) kind = 'TrueType Collection (TTC)';
    if (sig == 0x774F4646) kind = 'WOFF';
  }
  final hasKern = _indexOfBytes(b, [0x6B, 0x65, 0x72, 0x6E]) >= 0;
  final hasGpos = _indexOfBytes(b, [0x47, 0x50, 0x4F, 0x53]) >= 0;
  final hasFvar = _indexOfBytes(b, [0x66, 0x76, 0x61, 0x72]) >= 0;
  final famGuess = file.name.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'[-_]+'), ' ');
  final out = <String>[
    'Font:       ${file.name}',
    'Format:     $kind',
    'Size:       ${b.length} bytes (${(b.length / 1024).toStringAsFixed(1)} KB)',
    'Family:     ${_titleCase(famGuess)}',
    'Tables:     ${[if (hasKern) 'kern', if (hasGpos) 'GPOS', if (hasFvar) 'fvar (variable font)'].join(', ').ifEmpty('—')}',
    'Preview:    $previewText',
    'Size:       $previewSize px',
  ];
  return TptResult(
    output: out.join('\n'),
    detail: 'Loaded $kind font (${(b.length / 1024).toStringAsFixed(1)} KB).',
  );
}

extension _TptStringExt on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

int _indexOfBytes(Uint8List bytes, List<int> pattern) {
  if (pattern.isEmpty || bytes.length < pattern.length) return -1;
  for (var i = 0; i <= bytes.length - pattern.length; i++) {
    var ok = true;
    for (var j = 0; j < pattern.length; j++) {
      if (bytes[i + j] != pattern[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return i;
  }
  return -1;
}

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

TptResult _tptLineHeightCalc(Map<String, dynamic> v) {
  final fontSize = _d(v, 'fontSize', 16);
  final ratio = _d(v, 'ratio', 1.5);
  final baseFontSize = _d(v, 'baseFontSize', 16);
  final customRatioRaw = _s(v, 'customRatio').trim();
  final reverseTargetRaw = _s(v, 'reverseTarget').trim();
  final previewWidth = _d(v, 'previewWidth', 400);
  final customRatio = double.tryParse(customRatioRaw);
  final target = double.tryParse(reverseTargetRaw);
  final effRatio = customRatio != null && customRatio > 0 ? customRatio : ratio;
  final lineHeightPx = fontSize * effRatio;
  final rem = effRatio;
  final baseLine = baseFontSize * effRatio;
  final out = <String>[
    'Font size:       ${_formatNum(fontSize)} px',
    'Line-height ratio: ${_formatNum(effRatio)}',
    'Line height:     ${_formatNum(lineHeightPx)} px  (${_formatNum(rem, maxDecimals: 4)}em)',
    'Base font size:  ${_formatNum(baseFontSize)} px',
    'Base line height: ${_formatNum(baseLine)} px',
    'Preview width:   ${_formatNum(previewWidth)} px',
    'CSS:             line-height: ${_formatNum(effRatio, maxDecimals: 4)}; font-size: ${_formatNum(fontSize)}px;',
  ];
  if (target != null && target > 0 && fontSize > 0) {
    out.add('Reverse target:  ${_formatNum(target)} px → ratio ${_formatNum(target / fontSize, maxDecimals: 4)}');
  }
  out.add('');
  out.add('Common ratios: 1.2 tight · 1.4 body · 1.5 normal · 1.6 relaxed · 1.8 loose');
  out.add('Formula: line-height = font-size × ratio');
  return TptResult(output: out.join('\n'), detail: 'Line height calculated.');
}

class _TptPaper {
  final String name;
  final double wMm, hMm;
  const _TptPaper(this.name, this.wMm, this.hMm);
  double get areaCm2 => wMm * hMm / 100;
}

const List<_TptPaper> _tptPaperList = [
  _TptPaper('A0', 841, 1189), _TptPaper('A1', 594, 841),
  _TptPaper('A2', 420, 594), _TptPaper('A3', 297, 420),
  _TptPaper('A4', 210, 297), _TptPaper('A5', 148, 210),
  _TptPaper('A6', 105, 148), _TptPaper('A7', 74, 105),
  _TptPaper('A8', 52, 74), _TptPaper('A9', 37, 52),
  _TptPaper('A10', 26, 37),
  _TptPaper('B0', 1000, 1414), _TptPaper('B1', 707, 1000),
  _TptPaper('B2', 500, 707), _TptPaper('B3', 353, 500),
  _TptPaper('B4', 250, 353), _TptPaper('B5', 176, 250),
  _TptPaper('B6', 125, 176),
  _TptPaper('C0', 917, 1297), _TptPaper('C1', 648, 917),
  _TptPaper('C2', 458, 648), _TptPaper('C3', 324, 458),
  _TptPaper('C4', 229, 324), _TptPaper('C5', 162, 229),
  _TptPaper('C6', 114, 162),
  _TptPaper('Letter', 215.9, 279.4), _TptPaper('Legal', 215.9, 355.6),
  _TptPaper('Ledger', 279.4, 431.8), _TptPaper('Tabloid', 279.4, 431.8),
  _TptPaper('Executive', 184.2, 266.7), _TptPaper('Statement', 139.7, 215.9),
  _TptPaper('Half Letter', 139.7, 215.9), _TptPaper('Folio', 210, 330),
  _TptPaper('Quarto', 215, 275), _TptPaper('Business Card', 88.9, 50.8),
  _TptPaper('Postcard', 101.6, 152.4), _TptPaper('Square', 210, 210),
  _TptPaper('JIS B5', 182, 257), _TptPaper('JIS B4', 257, 364),
  _TptPaper('Arch A', 228.6, 304.8), _TptPaper('Arch B', 304.8, 457.2),
];

TptResult _tptPaperSizes(Map<String, dynamic> v) {
  final search = _s(v, 'search').trim().toLowerCase();
  final unit = _s(v, 'unit', 'mm');
  final first = _s(v, 'first', 'A4').trim().toLowerCase();
  final second = _s(v, 'second', 'Letter').trim().toLowerCase();
  _TptPaper? find(String name) {
    for (final p in _tptPaperList) {
      if (p.name.toLowerCase() == name) return p;
    }
    return null;
  }

  String fmt(_TptPaper p) {
    if (unit == 'in') {
      final w = (p.wMm / 25.4).toStringAsFixed(2);
      final h = (p.hMm / 25.4).toStringAsFixed(2);
      return '${p.name.padRight(14)} $w × $h in   (${p.wMm.toStringAsFixed(1)} × ${p.hMm.toStringAsFixed(1)} mm)';
    }
    final w = (p.wMm / 25.4).toStringAsFixed(2);
    final h = (p.hMm / 25.4).toStringAsFixed(2);
    return '${p.name.padRight(14)} ${p.wMm.toStringAsFixed(1)} × ${p.hMm.toStringAsFixed(1)} mm   ($w × $h in)';
  }

  final filtered = _tptPaperList
      .where((p) => search.isEmpty || p.name.toLowerCase().contains(search))
      .toList();
  final sb = StringBuffer();
  sb.writeln('PAPER SIZES (${filtered.length})');
  for (final p in filtered) {
    sb.writeln(fmt(p));
  }
  final a = find(first), b = find(second);
  if (a != null && b != null) {
    sb.writeln('');
    sb.writeln('COMPARE: ${a.name} vs ${b.name}');
    sb.writeln('  Area: ${a.areaCm2.toStringAsFixed(1)} cm² vs ${b.areaCm2.toStringAsFixed(1)} cm² (ratio ${(a.areaCm2 / b.areaCm2).toStringAsFixed(2)}×)');
    sb.writeln('  Diagonal: ${_formatNum(math.sqrt(a.wMm * a.wMm + a.hMm * a.hMm) / 25.4, maxDecimals: 2)} in vs ${_formatNum(math.sqrt(b.wMm * b.wMm + b.hMm * b.hMm) / 25.4, maxDecimals: 2)} in');
    sb.writeln('  Fits ${a.name} on ${b.name}: ${a.wMm <= b.wMm && a.hMm <= b.hMm ? 'Yes' : 'No'}');
  } else if (first.isNotEmpty || second.isNotEmpty) {
    sb.writeln('');
    if (a == null && first.isNotEmpty) sb.writeln('Unknown paper: $first');
    if (b == null && second.isNotEmpty) sb.writeln('Unknown paper: $second');
  }
  return TptResult(output: sb.toString().trimRight(), detail: 'Paper sizes listed.');
}

String _tptClampCss(double minPx, double maxPx, double minVw, double maxVw, double remBase) {
  final lo = math.min(minPx, maxPx);
  final hi = math.max(minPx, maxPx);
  final vwLo = math.min(minVw, maxVw);
  final vwHi = math.max(minVw, maxVw);
  final loRem = _formatNum(lo / remBase, maxDecimals: 4);
  final hiRem = _formatNum(hi / remBase, maxDecimals: 4);
  final slope = (hi - lo) / (vwHi - vwLo);
  final intercept = lo - slope * vwLo;
  final slopeVw = slope * 100;
  final interceptRem = _formatNum(intercept / remBase, maxDecimals: 4);
  final slopeStr = _formatNum(slopeVw, maxDecimals: 4);
  return 'clamp(${loRem}rem, ${interceptRem}rem + ${slopeStr}vw, ${hiRem}rem)';
}

TptResult _tptPxToRem(Map<String, dynamic> v) {
  final mode = _s(v, 'mode', 'px-to-rem');
  final baseRaw = _d(v, 'baseSize', 16);
  final base = baseRaw <= 0 ? 16.0 : baseRaw;
  final pxText = _s(v, 'pxValue').trim();
  final remText = _s(v, 'remValue').trim();
  final bulk = _s(v, 'bulkInput');
  final clampMin = _d(v, 'clampMin', 16);
  final clampMax = _d(v, 'clampMax', 24);
  final clampMinVw = _d(v, 'clampMinVw', 375);
  final clampMaxVw = _d(v, 'clampMaxVw', 1440);
  final sb = StringBuffer();
  sb.writeln('Base font size: ${_formatNum(base)} px  (1rem = ${_formatNum(base)}px)');
  if (mode == 'px-to-rem') {
    final px = double.tryParse(pxText.replaceAll('px', ''));
    if (px != null) {
      sb.writeln('${_formatNum(px)}px = ${_formatNum(px / base, maxDecimals: 4)}rem');
    }
  } else if (mode == 'rem-to-px') {
    final rem = double.tryParse(remText.replaceAll('rem', ''));
    if (rem != null) {
      sb.writeln('${_formatNum(rem)}rem = ${_formatNum(rem * base, maxDecimals: 4)}px');
    }
  } else {
    final px = double.tryParse(pxText.replaceAll('px', ''));
    final rem = double.tryParse(remText.replaceAll('rem', ''));
    if (px != null) sb.writeln('${_formatNum(px)}px = ${_formatNum(px / base, maxDecimals: 4)}rem');
    if (rem != null) sb.writeln('${_formatNum(rem)}rem = ${_formatNum(rem * base, maxDecimals: 4)}px');
  }
  if (bulk.trim().isNotEmpty) {
    sb.writeln('');
    sb.writeln('BULK CONVERSION');
    for (final token in bulk.split(RegExp(r'[,\s]+'))) {
      final t = token.trim();
      if (t.isEmpty) continue;
      if (t.endsWith('rem')) {
        final x = double.tryParse(t.substring(0, t.length - 3));
        if (x != null) sb.writeln('  $t  →  ${_formatNum(x * base, maxDecimals: 4)}px');
      } else {
        final x = double.tryParse(t.replaceAll('px', ''));
        if (x != null) sb.writeln('  ${_formatNum(x)}px  →  ${_formatNum(x / base, maxDecimals: 4)}rem');
      }
    }
  }
  sb.writeln('');
  sb.writeln('FLUID CLAMP');
  sb.writeln('  min: ${_formatNum(clampMin)}px = ${_formatNum(clampMin / base, maxDecimals: 4)}rem');
  sb.writeln('  max: ${_formatNum(clampMax)}px = ${_formatNum(clampMax / base, maxDecimals: 4)}rem');
  sb.writeln('  viewport: ${_formatNum(clampMinVw)}px → ${_formatNum(clampMaxVw)}px');
  sb.writeln('  CSS: font-size: ${_tptClampCss(clampMin, clampMax, clampMinVw, clampMaxVw, base)};');
  return TptResult(output: sb.toString().trimRight(), detail: 'Converted px/rem values.');
}

double _tptUnitToPx(double value, String unit, double baseFontSize) {
  switch (unit.toLowerCase()) {
    case 'px':
      return value;
    case 'pt':
      return value * 96 / 72;
    case 'pc':
      return value * 16;
    case 'in':
      return value * 96;
    case 'cm':
      return value * 96 / 2.54;
    case 'mm':
      return value * 96 / 25.4;
    case 'em':
    case 'rem':
      return value * baseFontSize;
    case 'agate':
      return value * 5.5 * 96 / 72;
    case 'cicero':
      return value * 12 * 96 / 72;
    default:
      return value;
  }
}

TptResult _tptTypographyCalc(Map<String, dynamic> v) {
  final rawValue = _d(v, 'inputValue', 16);
  final inputUnit = _s(v, 'inputUnit', 'px');
  final base = math.max(1.0, _d(v, 'baseFontSize', 16));
  final scaleBase = math.max(1.0, _d(v, 'scaleBase', 16));
  final ratio = math.max(1.01, _d(v, 'scaleRatio', 1.25));
  final stepsUp = _i(v, 'scaleUp', 5).clamp(0, 12);
  final stepsDown = _i(v, 'scaleDown', 3).clamp(0, 12);
  final scaleUnit = _s(v, 'scaleUnit', 'px');
  final clampMin = _d(v, 'clampMin', 16);
  final clampMax = _d(v, 'clampMax', 24);
  final clampMinVw = _d(v, 'clampMinVw', 375);
  final clampMaxVw = _d(v, 'clampMaxVw', 1440);

  final px = _tptUnitToPx(rawValue, inputUnit, base);
  String fromPx(double p, String unit) {
    switch (unit) {
      case 'rem':
      case 'em':
        return _formatNum(p / base, maxDecimals: 4);
      case 'pt':
        return _formatNum(p * 0.75, maxDecimals: 4);
      default:
        return _formatNum(p, maxDecimals: 4);
    }
  }

  final sb = StringBuffer();
  sb.writeln('UNIT CONVERSION');
  sb.writeln('  Input: ${_formatNum(rawValue)} $inputUnit = ${_formatNum(px, maxDecimals: 4)} px');
  for (final u in ['px', 'pt', 'pc', 'in', 'cm', 'mm', 'em', 'rem']) {
    late double val;
    switch (u) {
      case 'px':
        val = px;
      case 'pt':
        val = px * 72 / 96;
      case 'pc':
        val = px / 16;
      case 'in':
        val = px / 96;
      case 'cm':
        val = px * 2.54 / 96;
      case 'mm':
        val = px * 25.4 / 96;
      case 'em':
      case 'rem':
        val = px / base;
      default:
        val = px;
    }
    sb.writeln('  ${u.padRight(4)} ${_formatNum(val, maxDecimals: 4)}');
  }
  sb.writeln('');
  sb.writeln('TYPE SCALE  (base ${_formatNum(scaleBase)}px, ratio ${_formatNum(ratio, maxDecimals: 3)})');
  String scaleLine(double p) {
    final v = fromPx(p, scaleUnit);
    return '${v.padLeft(9)} $scaleUnit   ${_formatNum(p, maxDecimals: 2)} px';
  }
  for (var i = stepsUp; i >= 1; i--) {
    final p = scaleBase * math.pow(ratio, i);
    sb.writeln('  +$i  ${scaleLine(p)}');
  }
  sb.writeln('   0  ${scaleLine(scaleBase)}');
  for (var i = 1; i <= stepsDown; i++) {
    final p = scaleBase / math.pow(ratio, i);
    sb.writeln('  -$i  ${scaleLine(p)}');
  }
  sb.writeln('');
  sb.writeln('FLUID CLAMP');
  sb.writeln('  CSS: font-size: ${_tptClampCss(clampMin, clampMax, clampMinVw, clampMaxVw, base)};');
  return TptResult(output: sb.toString().trimRight(), detail: 'Typography values calculated.');
}

// ── Extractors ─────────────────────────────────────────────────────────────

TptResult _tptExtractor(String slug, Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final unique = _b(v, 'unique', true);
  List<String> extract(RegExp re, {String? trimChars}) {
    final out = <String>[];
    for (final m in re.allMatches(input)) {
      var x = m[0]!;
      if (trimChars != null) {
        while (x.isNotEmpty && trimChars.contains(x[x.length - 1])) {
          x = x.substring(0, x.length - 1);
        }
        while (x.isNotEmpty && trimChars.contains(x[0])) {
          x = x.substring(1);
        }
      }
      if (x.isNotEmpty) out.add(x);
    }
    return out;
  }

  const emailPat = r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}';
  const urlPat = r'(?:(?:https?|ftp):\/\/|www\.)[^\s<>"`]+';
  const phonePat = r'(?:\+?\d{1,3}[\s.\-]?)?(?:\(\d{2,4}\)|\d{2,4})[\s.\-]?\d{3,4}[\s.\-]?\d{3,4}(?:[\s.\-]?x\d+)?|\+\d{7,15}';
  const hashtagPat = "#[^\\s#.,!?;:()\\[\\]{}\"'`]+";
  const tagPat = "#[^\\s#.,!?;:()\\[\\]{}\"'`]+";
  List<String> results = const [];
  String label = slug;
  if (slug == 'url-extractor') {
    results = extract(RegExp(urlPat, caseSensitive: false), trimChars: '.,;:!?)]}\'"');
    label = 'URL';
  } else if (slug == 'email-extractor') {
    results = extract(RegExp(emailPat));
    label = 'email';
  } else if (slug == 'phone-extractor') {
    results = extract(RegExp(phonePat));
    // Filter out short year-like false positives.
    results = results.where((p) => p.replaceAll(RegExp(r'\D'), '').length >= 7).toList();
    label = 'phone number';
  } else if (slug == 'hashtag-extractor') {
    results = extract(RegExp(hashtagPat));
    label = 'hashtag';
  } else {
    final kind = _s(v, 'kind', 'email');
    String pat;
    switch (kind) {
      case 'url':
        pat = urlPat;
      case 'ip':
        pat = r'\b(?:(?:25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|1?\d?\d)\b';
      case 'phone':
        pat = phonePat;
      case 'number':
        pat = r'-?\d+(?:[.,]\d+)?';
      case 'date':
        pat = r'\b(?:\d{4}[-/.]\d{1,2}[-/.]\d{1,2}|\d{1,2}[-/.]\d{1,2}[-/.]\d{2,4}|(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]* \d{1,2},? \d{4})\b';
      case 'hashtag':
        pat = hashtagPat;
      case 'mention':
        pat = r'(?<![\w@])@[A-Za-z0-9_]{2,}';
      case 'uuid':
        pat = r'\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b';
      case 'hexcolor':
        pat = r'#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{3})\b';
      case 'email':
        pat = emailPat;
      case 'all':
        final groups = <String>[
          ...extract(RegExp(emailPat)),
          ...extract(RegExp(urlPat, caseSensitive: false), trimChars: '.,;:!?)]}\'"'),
          ...extract(RegExp(r'\b(?:\d{1,3}\.){3}\d{1,3}\b')),
          ...extract(RegExp(r'\b(?:\d{4}[-/.]\d{1,2}[-/.]\d{1,2}|[A-Z]{3,}-\d+)\b')),
          ...extract(RegExp(tagPat)),
          ...extract(RegExp(r'(?<![\w@])@[A-Za-z0-9_]{2,}')),
        ];
        results = groups;
        pat = '';
      default:
        pat = emailPat;
    }
    if (pat.isNotEmpty) {
      results = extract(
        RegExp(pat, caseSensitive: false),
        trimChars: kind == 'url' ? '.,;:!?)]}\'"' : null,
      );
    } else {
      results = results;
    }
    label = kind;
  }
  final total = results.length;
  final seen = <String>{};
  final kept = <String>[];
  for (final r in results) {
    final key = unique ? r.toLowerCase() : '$r#${kept.length}';
    if (seen.add(key)) kept.add(r);
  }
  return TptResult(
    output: kept.join('\n'),
    detail: total == 0
        ? 'No $label matches found.'
        : '${kept.length} unique $label${kept.length == 1 ? '' : 's'} extracted from $total match${total == 1 ? '' : 'es'}.',
    meta: {'count': kept.length, 'total': total},
  );
}
