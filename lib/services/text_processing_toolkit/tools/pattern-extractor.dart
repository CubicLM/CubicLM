part of '../../text_processing_toolkit_service.dart';

/// Pattern Extractor — tool implementation (pattern-extractor).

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

TptResult _tptPatternExtractorTool(Map<String, dynamic> v) =>
    _tptExtractor('pattern-extractor', v);

/// Declarative fields for this tool.
List<TptField> _tptFieldsPatternExtractor() => [
        _mult('input', 'Input',
            def:
                'Mail a@b.com, visit https://example.com, IP 192.168.1.1, price \$42.50 on 2026-12-26 #tech @user'),
        _choice('kind', 'Pattern',
            'email|url|ip|phone|number|date|hashtag|mention|uuid|hexcolor|all',
            def: 'email'),
        _bool('unique', 'Unique only', def: true),
      ];
