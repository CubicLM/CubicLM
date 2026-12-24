/// Translation prompt + output cleanup + chunking + detection
/// (pure functions, unit-testable).
///
/// Split from `translator_controller.dart`.
/// Contains: buildTranslationPrompt(), cleanTranslationOutput(),
///   cleanStreamingTranslationOutput(), chunkTextForTranslation(),
///   TranslationChunk, detectScriptLanguageId(), looksLikeBanglish(),
///   estimateTranslationMaxTokens(), translatorToneInstruction()
part of '../translator_controller.dart';

/// Tone ids offered as chips in the UI; 'natural' is the default.
const translatorTones = [
  'natural',
  'formal',
  'casual',
  'polite',
  'literal',
];

String translatorToneInstruction(String tone) {
  switch (tone) {
    case 'formal':
      return 'Use a formal, respectful register (formal pronouns and '
          'wording in the target language).';
    case 'casual':
      return 'Use a casual, friendly spoken register, as in everyday '
          'conversation.';
    case 'polite':
      return 'Use soft, polite wording; avoid blunt or abrupt phrasing.';
    case 'literal':
      return 'Translate closely and literally, staying grammatical, '
          'without adding or dropping meaning.';
    case 'natural':
    default:
      return 'Translate naturally and faithfully, preserving the tone '
          'and meaning of the original.';
  }
}

/// Strict small-model-friendly prompt: translation only, nothing else.
///
/// Bn↔En gets the specialized rules from `assets/skills/bn_en_translator.md`
/// (natural chalit Bengali, localized idioms, placeholders untouched) —
/// and Banglish input (Bengali written in Latin letters) is called out
/// explicitly, which the generic prompt handled badly ("no romanization"
/// made small models transliterate word-by-word instead of translating).
String buildTranslationPrompt({
  required String sourceLabel,
  required String targetLabel,
  required String text,
  String sourceId = '',
  String targetId = '',
  String tone = 'natural',
}) {
  final isBnEnPair =
      (sourceId == 'bn' && targetId == 'en') ||
          (sourceId == 'en' && targetId == 'bn');
  final banglish = sourceId == 'bn' && looksLikeBanglish(text);
  final b = StringBuffer()
    ..write('Translate the following text from $sourceLabel to $targetLabel. ')
    ..write('Output ONLY the translation — no explanations, no quotes, '
        'no notes:\n\n');
  if (isBnEnPair) {
    b.write('Bengali-English rules: translate meaning, not words; '
        'localize idioms naturally. For Bengali output use clear, '
        'natural chalit-bhasha (not overly formal sadhu-bhasha). ');
    if (banglish) {
      b.write('The input is Banglish — Bengali written in Latin letters. '
          'Translate its meaning into natural ${targetId == 'bn' ? 'Bengali script' : 'English'}; '
          'do not transliterate word by word. ');
    }
  }
  b.write('${translatorToneInstruction(tone)} '
      'Preserve line breaks, numbers, names, URLs, code and placeholders '
      'like {name} unchanged.\n\n$text');
  return b.toString();
}

/// Removes reasoning blocks (`<think>…</think>` and variants) that
/// thinking models emit before the actual translation. An unclosed
/// block (truncated reasoning, no translation yet) cuts everything
/// from its opening tag onward.
String _stripThinkBlocks(String v) {
  var out =
      v.replaceAll(RegExp(r'<(think|thinking|thought)>.*?</\1>',
          caseSensitive: false, dotAll: true), '');
  final open = RegExp(r'<(think|thinking|thought)>', caseSensitive: false)
      .firstMatch(out);
  if (open != null) out = out.substring(0, open.start);
  return out.trim();
}

/// Small models often echo the input, wrap output in quotes/fences,
/// prefix a preamble ("Here is the translation:"), or leak
/// <think> reasoning. Strip all of these.
/// Paragraphs and internal line breaks are preserved.
String cleanTranslationOutput(String raw, String inputEcho) {
  var v = _stripThinkBlocks(raw.trim());
  if (v.isEmpty) return v;
  final input = inputEcho.trim();
  if (input.isNotEmpty && v.startsWith(input)) {
    v = v.substring(input.length).trim();
  } else if (input.isNotEmpty && input.contains('\n')) {
    final firstLine = input.split('\n').first.trim();
    if (firstLine.isNotEmpty && v.startsWith('$firstLine\n')) {
      v = v.substring(firstLine.length + 1).trim();
    }
  }
  v = _stripPreamble(v);
  // Code fences (with or without a language tag).
  v = v.replaceAll(RegExp(r'^```\w*[^\S\r\n]*\r?\n?'), '').trim();
  v = v.replaceAll(RegExp(r'\r?\n?```$'), '').trim();
  // Whole-output bold wrapper.
  if (v.length >= 4 && v.startsWith('**') && v.endsWith('**')) {
    v = v.substring(2, v.length - 2).trim();
  }
  // Surrounding quotes (possibly repeated after fence stripping).
  for (var i = 0; i < 2 && v.length >= 2; i++) {
    const pairs = [
      ['"', '"'],
      ["'", "'"],
      ['«', '»'],
      ['“', '”'],
      ['‘', '’'],
    ];
    var stripped = false;
    for (final p in pairs) {
      if (v.startsWith(p[0]) && v.endsWith(p[1])) {
        // Don't strip a lone apostrophe pair inside words like 'tis'.
        if (p[0] == "'" && v.length < 3) continue;
        v = v.substring(1, v.length - 1).trim();
        stripped = true;
        break;
      }
    }
    if (!stripped) break;
  }
  return v.trim();
}

final _preambleRe = RegExp(
  r"^(here('s| is)?\s+(the\s+|your\s+)?translation|translation|translated\s+(text|version)|"
  r"অনুবাদ|अनुवाद|ترجمہ|الترجمة)\s*(?:[:：]\s+|[:：.-]?\s*(\n|$))",
  caseSensitive: false,
);

String _stripPreamble(String v) {
  var out = v;
  // At most two preamble lines ("Here is…:" + blank) — never eat content.
  for (var i = 0; i < 2; i++) {
    final m = _preambleRe.firstMatch(out);
    if (m == null) break;
    out = out.substring(m.end).trimLeft();
    if (out.isEmpty) break;
  }
  return out;
}

/// Cleanup applied WHILE streaming: hide a still-empty preamble/fence so
/// the user never sees "Here is the translation:" flicker, and never
/// strip a closing quote that has not arrived yet. The final result is
/// passed through [cleanTranslationOutput] again.
String cleanStreamingTranslationOutput(String raw, String inputEcho) {
  var v = _stripThinkBlocks(raw.trimLeft());
  if (v.isEmpty) return '';
  // Opening fence line (``` or ```en) — content may still be streaming.
  v = v.replaceAll(RegExp(r'^```\w*[^\S\r\n]*\r?\n?'), '');
  final trimmed = v.trimLeft();
  final m = _preambleRe.firstMatch(trimmed);
  if (m != null) {
    final rest = trimmed.substring(m.end);
    // Preamble line with nothing after it yet → show nothing.
    if (rest.trim().isEmpty) return '';
    v = rest;
  } else {
    v = trimmed;
  }
  // Echo of the source at the very start of the stream.
  final input = inputEcho.trim();
  if (input.isNotEmpty && v.startsWith(input)) {
    v = v.substring(input.length).trimLeft();
  }
  // A single opening quote while streaming is fence-like noise.
  if (v.length > 1 &&
      (v.startsWith('"') || v.startsWith('“') || v.startsWith('«'))) {
    v = v.substring(1);
  }
  return _stripPreamble(v.trimLeft());
}

/// One chunk of source text plus the separator that followed it in the
/// original, so translated chunks can be re-joined faithfully.
class TranslationChunk {
  final String text;
  final String separatorAfter;
  const TranslationChunk(this.text, this.separatorAfter);
}

/// Splits [text] into chunks of at most [maxChars] on paragraph, then
/// sentence boundaries (hard-split on spaces as a last resort), keeping
/// separators so `chunks.map((c) => c.text + c.separatorAfter).join()`
/// reconstructs the normalized input.
List<TranslationChunk> chunkTextForTranslation(String text,
    {int maxChars = 700}) {
  final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  if (normalized.trim().isEmpty) return const [];

  // Paragraphs with their following separator.
  final paras = <({String text, String sepAfter})>[];
  var start = 0;
  for (final m in RegExp(r'\n{2,}').allMatches(normalized)) {
    paras.add(
        (text: normalized.substring(start, m.start), sepAfter: m.group(0)!));
    start = m.end;
  }
  paras.add((text: normalized.substring(start), sepAfter: ''));

  // Flatten paragraphs into pieces that each fit, remembering separators.
  final pieces = <({String text, String sepAfter})>[];
  for (final p in paras) {
    final sub = _splitLongSegment(p.text, maxChars);
    for (var i = 0; i < sub.length; i++) {
      final isLast = i == sub.length - 1;
      pieces.add((
        text: sub[i],
        sepAfter: isLast ? p.sepAfter : ' ',
      ));
    }
  }

  // Greedily pack pieces into chunks.
  final chunks = <TranslationChunk>[];
  var buf = '';
  var pendingSep = '';
  for (final piece in pieces) {
    if (buf.isEmpty) {
      buf = piece.text;
    } else if (buf.length + pendingSep.length + piece.text.length <=
        maxChars) {
      buf = '$buf$pendingSep${piece.text}';
    } else {
      chunks.add(TranslationChunk(buf, pendingSep));
      buf = piece.text;
    }
    pendingSep = piece.sepAfter;
  }
  if (buf.isNotEmpty) chunks.add(TranslationChunk(buf, pendingSep));
  return chunks;
}

/// Splits one paragraph into sentence-ish pieces of at most [maxChars].
List<String> _splitLongSegment(String segment, int maxChars) {
  if (segment.length <= maxChars) return [segment];
  final pieces = <String>[];
  var start = 0;
  var i = 0;
  bool isSentenceEnd(int idx) {
    final c = segment[idx];
    if (c == '\n') return true;
    if (c == '.' || c == '!' || c == '?' || c == '।' || c == '…') {
      return idx + 1 >= segment.length || segment[idx + 1] == ' ';
    }
    return false;
  }

  while (i < segment.length) {
    if (isSentenceEnd(i) && i - start + 1 >= maxChars ~/ 2) {
      final end = i + 1;
      if (end < segment.length && segment[end] == ' ') {
        pieces.add(segment.substring(start, end));
        start = end + 1;
        i = start;
        continue;
      }
    }
    if (i - start >= maxChars) {
      // Hard split at the last space before the limit.
      var cut = segment.lastIndexOf(' ', i);
      if (cut <= start) cut = i;
      pieces.add(segment.substring(start, cut));
      start = cut == i ? i : cut + 1;
      i = start;
      continue;
    }
    i++;
  }
  if (start < segment.length) pieces.add(segment.substring(start));
  return pieces.where((p) => p.isNotEmpty).toList();
}

/// Rough token budget for a chunk: ~1 token per 2 chars of typical text,
/// headroom for scripts that tokenize denser (Bengali/CJK), clamped so a
/// small local context is never blown by a single chunk.
int estimateTranslationMaxTokens(String text) {
  // Headroom beyond the plain per-char estimate: scripts like Bengali
  // tokenize denser, and thinking models spend tokens on reasoning
  // before the translation. Clamped so a single chunk never blows a
  // small local context.
  final est = (text.length * 1.1).ceil() + 192;
  return est.clamp(256, 2048);
}

/// Script-based language detection for the non-Latin languages in the
/// catalog. Returns null for Latin-script text (ambiguous between
/// en/es/fr/… — the model prompt handles those) and for empty input.
String? detectScriptLanguageId(String text) {
  if (text.trim().isEmpty) return null;
  int count(RegExp re) => re.allMatches(text).length;
  final counts = <String, int>{
    'bn': count(RegExp(r'[\u0980-\u09FF]')),
    'hi': count(RegExp(r'[\u0900-\u097F]')),
    'zh': count(RegExp(r'[\u3400-\u9FFF\uF900-\uFAFF]')),
    'ja': count(RegExp(r'[\u3040-\u30FF]')),
    'ko': count(RegExp(r'[\uAC00-\uD7AF\u1100-\u11FF]')),
    'th': count(RegExp(r'[\u0E00-\u0E7F]')),
    'ru': count(RegExp(r'[\u0400-\u04FF]')),
  };
  final arabic = count(RegExp(r'[\u0600-\u06FF\u0750-\u077F]'));
  if (arabic > 0) {
    // Urdu-specific letters distinguish Urdu from Arabic/Persian.
    final urduSpecific = count(RegExp(r'[ٹڈڑےڪ]'));
    counts[urduSpecific > 0 ? 'ur' : 'ar'] = arabic;
  }
  String? best;
  var bestCount = 0;
  counts.forEach((id, n) {
    if (n > bestCount) {
      best = id;
      bestCount = n;
    }
  });
  return bestCount >= 1 ? best : null;
}

const _banglishWords = {
  'ami', 'amar', 'amader', 'tumi', 'tomar', 'apni', 'apnar', 'se', 'tar',
  'eta', 'ota', 'etti', 'ki', 'kemon', 'keno', 'kothay', 'kokhon',
  'ache', 'acho', 'chilo', 'hobe', 'korchi', 'korcho', 'kore', 'koro',
  'na', 'nah', 'bhai', 'vai', 'apu', 'didi', 'dada', 'ekhon', 'tokhon',
  'ajke', 'kalke', 'aj', 'kal', 'bhalo', 'kharup', 'dhonnobad', 'shathe',
  'sathe', 'theke', 'jonno', 'moto', 'khub', 'onek', 'bari', 'barite',
  'ghor', 'manush', 'chele', 'meye', 'baccha', 'taka', 'khabar', 'khaoa',
  'jachhi', 'aschi', 'gechi', 'kheye', 'bolchi', 'bollo', 'bujhi', 'bujho',
};

/// True when Latin-script text is actually Bengali written in Latin
/// letters (Banglish) rather than English — two or more characteristic
/// Banglish words and no Bengali glyphs present.
bool looksLikeBanglish(String text) {
  if (RegExp(r'[\u0980-\u09FF]').hasMatch(text)) return false;
  final words = RegExp(r"[a-z']+")
      .allMatches(text.toLowerCase())
      .map((m) => m.group(0)!)
      .where(_banglishWords.contains)
      .length;
  return words >= 2;
}
