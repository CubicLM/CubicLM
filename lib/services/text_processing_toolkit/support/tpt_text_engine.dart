part of '../../text_processing_toolkit_service.dart';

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
      return _tptUrlExtractorTool(v);
    case 'email-extractor':
      return _tptEmailExtractorTool(v);
    case 'phone-extractor':
      return _tptPhoneExtractorTool(v);
    case 'hashtag-extractor':
      return _tptHashtagExtractorTool(v);
    case 'pattern-extractor':
      return _tptPatternExtractorTool(v);
  }
  return null;
}

// ── Core Tools ─────────────────────────────────────────────────────────────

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

  int cmpNatural(String a, String b) {
    final x = ci ? a.toLowerCase() : a;
    final y = ci ? b.toLowerCase() : b;
    final tokenRe = RegExp(r'\d+|\D+');
    final xt = tokenRe.allMatches(x).map((m) => m[0]!).toList();
    final yt = tokenRe.allMatches(y).map((m) => m[0]!).toList();
    final len = math.min(xt.length, yt.length);
    for (var i = 0; i < len; i++) {
      final xa = xt[i], yb = yt[i];
      final xn = int.tryParse(xa);
      final yn = int.tryParse(yb);
      final c = (xn != null && yn != null)
          ? xn.compareTo(yn)
          : xa.compareTo(yb);
      if (c != 0) return c;
    }
    return xt.length.compareTo(yt.length);
  }

  switch (mode) {
    case 'natural':
      copy.sort(cmpNatural);
    case 'natural-desc':
      copy.sort((a, b) => cmpNatural(b, a));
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

String _tptDurationLabel(double minutes) {
  if (minutes <= 0) return '0s';
  final totalSec = (minutes * 60).round();
  if (totalSec < 60) return '$totalSec sec';
  final m = totalSec ~/ 60;
  final s = totalSec % 60;
  return s == 0 ? '$m min' : '$m min $s sec';
}

extension _TptStringExt on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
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
