part of '../../text_processing_toolkit_service.dart';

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
