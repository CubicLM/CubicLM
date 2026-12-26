part of '../../text_processing_toolkit_service.dart';

/// Shavian Transliterator — tool implementation (shavian-transliterator).

const Map<String, String> _tptShavianIpa = {
  '𐑐': 'p', '𐑑': 't', '𐑒': 'k', '𐑓': 'f', '𐑔': 'θ', '𐑕': 's',
  '𐑖': 'ʃ', '𐑗': 'tʃ', '𐑚': 'b', '𐑛': 'd', '𐑜': 'ɡ', '𐑝': 'v',
  '𐑞': 'ð', '𐑟': 'z', '𐑠': 'ʒ', '𐑡': 'dʒ', '𐑘': 'j', '𐑢': 'w',
  '𐑙': 'ŋ', '𐑣': 'h', '𐑥': 'm', '𐑯': 'n', '𐑤': 'l', '𐑮': 'r',
  '𐑨': 'æ', '𐑩': 'ə', '𐑪': 'ɒ', '𐑫': 'ʊ', '𐑦': 'ɪ', '𐑧': 'ɛ',
  '𐑳': 'ʌ', '𐑱': 'eɪ', '𐑰': 'iː', '𐑲': 'aɪ', '𐑴': 'oʊ', '𐑵': 'uː',
  '𐑶': 'ɔɪ', '𐑬': 'aʊ', '𐑷': 'ɔː', '𐑸': 'ɑːr', '𐑹': 'ɔːr',
  '𐑺': 'ɛər', '𐑻': 'ɜːr', '𐑼': 'ɚ', '𐑽': 'ɪər', '𐑾': 'ɪə', '𐑿': 'juː',
};

/// Grapheme-to-phoneme rules for a native, rule-based Shavian transliterator.

const List<List<String>> _tptShavianRules = [
  ['tion', '𐑖𐑩𐑯'], ['sion', '𐑠𐑩𐑯'], ['ture', '𐑗𐑼'],
  ['ough', '𐑴'], ['augh', '𐑷'], ['eigh', '𐑱'], ['ough', '𐑴'],
  ['ight', '𐑲𐑑'], ['ould', '𐑫𐑛'], ['ious', '𐑾𐑕'], ['eous', '𐑾𐑕'],
  ['tch', '𐑗'], ['dge', '𐑡'], ['sch', '𐑕𐑒'], ['scr', '𐑕𐑒𐑮'],
  ['shr', '𐑖𐑮'], ['thr', '𐑔𐑮'], ['str', '𐑕𐑑𐑮'], ['spl', '𐑕𐑐𐑤'],
  ['spr', '𐑕𐑐𐑮'], ['kn', '𐑯'], ['wr', '𐑮'], ['gn', '𐑯'], ['ph', '𐑓'],
  ['wh', '𐑢'], ['gh', ''], ['th', '𐑔'], ['sh', '𐑖'], ['ch', '𐑗'],
  ['ng', '𐑙'], ['nk', '𐑙𐑒'], ['qu', '𐑒𐑢'], ['ck', '𐑒'],
  ['ee', '𐑰'], ['ea', '𐑰'], ['oo', '𐑵'], ['ou', '𐑬'], ['ow', '𐑬'],
  ['oi', '𐑶'], ['oy', '𐑶'], ['ai', '𐑱'], ['ay', '𐑱'], ['ei', '𐑱'],
  ['ey', '𐑱'], ['ie', '𐑰'], ['aw', '𐑷'], ['au', '𐑷'], ['er', '𐑼'],
  ['ir', '𐑻'], ['ur', '𐑻'], ['or', '𐑹'], ['ar', '𐑸'], ['ew', '𐑿'],
  ['a', '𐑨'], ['b', '𐑚'], ['c', '𐑒'], ['d', '𐑛'], ['e', '𐑧'],
  ['f', '𐑓'], ['g', '𐑜'], ['h', '𐑣'], ['i', '𐑦'], ['j', '𐑡'],
  ['k', '𐑒'], ['l', '𐑤'], ['m', '𐑥'], ['n', '𐑯'], ['o', '𐑪'],
  ['p', '𐑐'], ['q', '𐑒'], ['r', '𐑮'], ['s', '𐑕'], ['t', '𐑑'],
  ['u', '𐑳'], ['v', '𐑝'], ['w', '𐑢'], ['x', '𐑒𐑕'], ['y', '𐑘'],
  ['z', '𐑟'],
];

List<String> _tptShavianWord(String word) {
  final lower = word.toLowerCase();
  var effective = lower;
  if (lower.length > 2 &&
      lower.endsWith('e') &&
      !RegExp(r'[aeiouy]').hasMatch(lower[lower.length - 2])) {
    effective = lower.substring(0, lower.length - 1);
  }
  final out = <String>[];
  var i = 0;
  while (i < effective.length) {
    var matched = false;
    for (final rule in _tptShavianRules) {
      final g = rule[0];
      if (effective.startsWith(g, i)) {
        for (final r in rule[1].runes) {
          out.add(String.fromCharCode(r));
        }
        i += g.length;
        matched = true;
        break;
      }
    }
    if (!matched) i++;
  }
  // Preserve a final silent 'e' marker when it changes a consonant + le ending.
  if (effective != lower) {
    // Silent final e is not written in Shavian.
  }
  return out;
}

TptResult _tptShavian(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final showIpa = _b(v, 'showIpa', true);
  final shavianOut = StringBuffer();
  final ipaOut = StringBuffer();
  var words = 0;
  for (final r in input.runes) {
    final c = String.fromCharCode(r);
    if (RegExp(r"[A-Za-z']").hasMatch(c)) {
      shavianOut.write(c);
      ipaOut.write(c);
    } else {
      shavianOut.write(c);
      ipaOut.write(c);
    }
  }
  var resultShavian = shavianOut.toString();
  var resultIpa = ipaOut.toString();
  final sBuf = StringBuffer();
  final iBuf = StringBuffer();
  final buf = StringBuffer();
  void flushWord() {
    final w = buf.toString();
    buf.clear();
    if (w.isEmpty) return;
    if (RegExp(r"[A-Za-z]").hasMatch(w)) {
      words++;
      final phonemes = _tptShavianWord(w);
      for (final p in phonemes) {
        sBuf.write(p);
        iBuf.write(_tptShavianIpa[p] ?? '');
      }
    } else {
      sBuf.write(w);
      iBuf.write(w);
    }
  }

  for (final r in input.runes) {
    final c = String.fromCharCode(r);
    if (RegExp(r"[A-Za-z']").hasMatch(c)) {
      buf.write(c);
    } else if (c == "'" && buf.isNotEmpty) {
      buf.write(c);
    } else {
      flushWord();
      sBuf.write(c);
      iBuf.write(c);
    }
  }
  flushWord();
  resultShavian = sBuf.toString();
  resultIpa = iBuf.toString();
  resultShavian = _tptShavianCapitalize(input, resultShavian);
  final sb = StringBuffer();
  sb.writeln('SHAVIAN');
  sb.writeln(resultShavian);
  if (showIpa) {
    sb.writeln('');
    sb.writeln('IPA');
    sb.writeln('/$resultIpa/');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Transliterated $words word${words == 1 ? '' : 's'} with rule-based Shavian spelling.',
    meta: {'shavian': resultShavian, 'ipa': resultIpa},
  );
}

String _tptShavianCapitalize(String original, String shavian) {
  // Shavian has no case; add the namer dot (·) after a word when the English
  // source word starts with an uppercase letter.
  final out = StringBuffer();
  final shav = shavian.runes.toList();
  // Align word-start capitals by scanning English words and Shavian words in
  // parallel (rule transliteration preserves all word separators).
  final origWords = RegExp(r"[A-Za-z']+").allMatches(original).toList();
  final shavRunes = shav;
  // Instead of mapping positions exactly, append namer dots after words whose
  // English counterpart started uppercase by walking the Shavian text words.
  final wordTokens = <List<int>>[];
  var i = 0;
  while (i < shavRunes.length) {
    final r = shavRunes[i];
    final isLetter = r >= 0x10450 && r <= 0x1047F;
    if (isLetter) {
      final start = i;
      while (i < shavRunes.length && shavRunes[i] >= 0x10450 && shavRunes[i] <= 0x1047F) {
        i++;
      }
      wordTokens.add([start, i]);
    } else {
      i++;
    }
  }
  final upperFlags = <bool>[];
  for (final m in origWords) {
    final w = m[0]!;
    upperFlags.add(w.isNotEmpty && w[0] == w[0].toUpperCase() && w[0] != w[0].toLowerCase());
  }
  for (var k = 0; k < shavRunes.length; k++) {
    out.writeCharCode(shavRunes[k]);
    for (var wi = 0; wi < wordTokens.length; wi++) {
      if (wordTokens[wi][1] - 1 == k && wi < upperFlags.length && upperFlags[wi]) {
        out.write('\u00B7');
      }
    }
  }
  return out.toString();
}

// ── Number base ────────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsShavianTransliterator() => [
        _mult('input', 'English text', def: 'Hello, world! Welcome to CubicLM.'),
        _bool('showIpa', 'Show IPA pronunciation', def: true),
      ];
