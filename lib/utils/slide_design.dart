/// Deterministic deck-wide design pass — the "design engine" of
/// CubicSlide Maker (Gamma.app applies layout rhythm and budgets with a
/// deterministic pass too; the model never places pixels).
///
/// Pure Dart (no Flutter imports) so it is unit-testable: variant rhythm,
/// per-layout content budgets, icon filling, structural fallbacks and an
/// issue auditor used by [SlideDeckController.auditDeck] / polish.
library;

import 'slide_deck.dart';

class SlideDesignPass {
  SlideDesignPass._();

  /// Max points per layout. Enforced after every generation so no card
  /// overflows the canvas regardless of what the model emitted.
  static const pointBudgets = <String, int>{
    'bullets': 6,
    'icongrid': 6,
    'summary': 5,
    'split': 4,
    'timeline': 6,
    'process': 5,
    'fullimage': 1,
    'cover': 2,
    'team': 4,
    'showcase': 4,
    'faq': 5,
  };

  static const maxStats = 4;
  static const maxSteps = 6;
  static const maxTableCols = 6;

  /// Text-amount presets (Gamma "Amount of text"): budget multiplier per
  /// layout plus the audit density ceiling (words per card).
  static const amountFactors = <String, double>{
    'Minimal': 0.55,
    'Concise': 1.0,
    'Detailed': 1.15,
    'Extensive': 1.4,
  };

  static const amountWordCeilings = <String, int>{
    'Minimal': 45,
    'Concise': 90,
    'Detailed': 170,
    'Extensive': 240,
  };

  /// Point budget for [layout] at text [amount] (Concise = base table).
  static int budgetFor(String layout, {String amount = 'Concise'}) {
    final base = pointBudgets[layout] ?? 6;
    final factor = amountFactors[amount] ?? 1.0;
    final scaled = (base * factor).ceil();
    final cap = (layout == 'bullets' || layout == 'icongrid') ? 8 : base + 2;
    return scaled.clamp(1, cap > base ? cap : base);
  }

  /// Rotation used when the model omits icons on grid cards.
  static const defaultGridIcons = [
    'zap',
    'users',
    'bar-chart',
    'target',
    'lightbulb',
    'globe',
  ];

  /// Deterministic card built straight from an outline item — used when the
  /// model returns nothing usable for one card, so a deck is NEVER left
  /// with a hole (Gamma's "every outline entry becomes a card" rule).
  /// Layout-locked, budgeted and structure-normalized like model output.
  static Slide fallbackSlideFromOutline(SlideOutline o,
      {String amount = 'Concise'}) {
    final layout = Slide.normLayout(o.layout);
    final s = Slide(
      title: o.title,
      points: List<String>.from(o.keyPoints),
      layout: layout,
      imagePrompt: o.imageQuery,
      notes: o.intent,
    );
    if (layout == 'chart' && o.keyPoints.isNotEmpty) {
      final items = <Map<String, dynamic>>[];
      for (final p in o.keyPoints) {
        final m = RegExp(r'^(.+?)[:\-–]\s*([\d.]+)\s*(.*)$').firstMatch(p);
        if (m != null) {
          items.add({'label': m.group(1)!.trim(), 'value': m.group(2)!});
        }
      }
      if (items.isNotEmpty) {
        s.chartData = {'type': 'bar', 'items': items};
      }
    }
    normalizeStructure(s);
    enforceBudgets(s, amount);
    fillIcons(s);
    return s;
  }

  /// Splits pasted text into outline items (Gamma "Paste in text"):
  /// `---` lines separate cards (slide-by-slide control); without them,
  /// markdown headings (`#`/`##`) start new cards. First line of a block
  /// is its title, the rest are key points.
  static List<SlideOutline> outlineFromPastedText(String text) {
    var blocks = text
        .split(RegExp(r'^\s*---\s*$', multiLine: true))
        .map((b) => b.trim())
        .where((b) => b.isNotEmpty)
        .toList();
    if (blocks.length <= 1) {
      // No separators: fall back to heading starts (line-wise — Dart
      // RegExp has no lookahead).
      final byHeading = <String>[];
      final current = StringBuffer();
      final headingRe = RegExp(r'^#{1,3}\s+');
      for (final line in text.split('\n')) {
        if (headingRe.hasMatch(line) && current.toString().trim().isNotEmpty) {
          byHeading.add(current.toString());
          current.clear();
        }
        current.writeln(line);
      }
      if (current.toString().trim().isNotEmpty) {
        byHeading.add(current.toString());
      }
      if (byHeading.length > 1) blocks = byHeading;
    }
    final out = <SlideOutline>[];
    for (final block in blocks) {
      final lines = block
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      if (lines.isEmpty) continue;
      String clean(String l) =>
          l.replaceFirst(RegExp(r'^#{1,3}\s+'), '').replaceFirst(RegExp(r'^[-*•]\s+'), '').trim();
      out.add(SlideOutline(
        title: clean(lines.first),
        layout: 'bullets',
        keyPoints: [for (final l in lines.skip(1)) clean(l)],
      ));
    }
    return out;
  }

  /// Applies the full deck-wide pass. [keepVariant] preserves explicit
  /// model- or user-chosen variants (restyle keeps its own choices).
  static void applyDeck(List<Slide> slides,
      {bool keepVariant = false, String amount = 'Concise'}) {
    assignVariantRhythm(slides, keepVariant: keepVariant);
    assignSectionNumbers(slides);
    for (final s in slides) {
      enforceBudgets(s, amount);
      fillIcons(s);
      normalizeStructure(s);
    }
  }

  /// Numbers section cards 1..N in deck order (drives the ghost numeral).
  static void assignSectionNumbers(List<Slide> slides) {
    var n = 0;
    for (final s in slides) {
      if (s.layout == 'section') {
        n++;
        s.sectionNo = n;
      } else {
        s.sectionNo = 0;
      }
    }
  }

  /// Gamma-style card-background rhythm: emphasis cards get filled
  /// variants, content cards alternate plain/soft for visual pacing.
  static void assignVariantRhythm(List<Slide> slides,
      {bool keepVariant = false}) {
    var contentIndex = 0;
    for (var i = 0; i < slides.length; i++) {
      final s = slides[i];
      if (!keepVariant && s.variant != 'plain') s.variant = 'plain';
      if (keepVariant && s.variant != 'plain') continue;

      switch (s.layout) {
        case 'section':
        case 'bignumber':
          s.variant = 'accent';
          break;
        case 'summary':
          // Closing punch only on the final card.
          s.variant = i == slides.length - 1 ? 'dark' : 'plain';
          break;
        case 'cover':
        case 'quote':
        case 'chart':
        case 'table':
        case 'fullimage':
          s.variant = 'plain';
          break;
        default:
          // Alternate plain/soft so consecutive text cards breathe.
          s.variant = contentIndex.isOdd ? 'soft' : 'plain';
          contentIndex++;
      }
    }
  }

  /// Trims a card to its layout budget (scaled by text [amount]) and
  /// clamps numeric collections.
  static void enforceBudgets(Slide s, [String amount = 'Concise']) {
    final budget = pointBudgets.containsKey(s.layout)
        ? budgetFor(s.layout, amount: amount)
        : null;
    if (budget != null && s.points.length > budget) {
      s.points = s.points.sublist(0, budget);
      if (s.icons != null && s.icons!.length > budget) {
        s.icons = s.icons!.sublist(0, budget);
      }
    }
    if (s.stats.length > maxStats) {
      s.stats = s.stats.sublist(0, maxStats);
    }
    if (s.steps.length > maxSteps) {
      s.steps = s.steps.sublist(0, maxSteps);
    }
    for (final row in s.tableData) {
      if (row.length > maxTableCols) row.removeRange(maxTableCols, row.length);
    }
    if (s.tableData.length > 12) {
      s.tableData = s.tableData.sublist(0, 12);
    }
  }

  /// Keyword → Lucide icon (only names the canvas renderer understands).
  /// Smart matching: the point's own words pick the icon; rotation is the
  /// last resort for unclassifiable lines.
  static String iconForPoint(String point, int fallbackIndex) {
    final t = point.toLowerCase();
    bool has(List<String> words) => words.any(t.contains);
    // Security first: "secure payments" should read as shield, not money.
    if (has(['secure', 'security', 'privacy', 'protect', 'encrypt'])) {
      return t.contains('privacy') ? 'lock' : 'shield';
    }
    if (has(['revenue', 'price', 'pricing', 'cost', 'profit', 'sales',
      'income', 'budget', '\$', 'taka', 'payment'])) {
      return 'dollar-sign';
    }
    if (has(['growth', 'grew', 'market', 'trend', 'increase', 'rising'])) {
      return 'trending-up';
    }
    if (has(['chart', 'data', 'analytics', 'metric', 'statistic'])) {
      return 'bar-chart';
    }
    if (has(['team', 'people', 'user', 'hire', 'customer', 'audience'])) {
      return 'users';
    }
    if (has(['time', 'deadline', 'schedule', 'fast', 'speed', 'quick'])) {
      return has(['fast', 'speed', 'quick']) ? 'zap' : 'clock';
    }
    if (has(['launch', 'rocket', 'deploy', 'ship'])) return 'rocket';
    if (has(['goal', 'target', 'objective', 'mission'])) return 'target';
    if (has(['idea', 'innovation', 'creative', 'solution'])) {
      return 'lightbulb';
    }
    if (has(['global', 'world', 'international', 'export'])) return 'globe';
    if (has(['quality', 'award', 'best', 'top', 'excellence'])) {
      return 'award';
    }
    if (has(['support', 'help', 'service', 'care'])) return 'heart';
    if (has(['plan', 'roadmap', 'milestone', 'step'])) return 'flag';
    if (has(['email', 'message', 'contact', 'call', 'phone'])) {
      return t.contains('phone') || t.contains('call') ? 'phone' : 'send';
    }
    if (has(['code', 'software', 'develop', 'tech', 'ai ', 'platform'])) {
      return 'code';
    }
    if (has(['database', 'storage', 'server', 'cloud'])) {
      return t.contains('database') || t.contains('storage')
          ? 'database'
          : 'cloud';
    }
    if (has(['search', 'find', 'discover'])) return 'search';
    if (has(['money', 'fund', 'invest'])) return 'dollar-sign';
    return defaultGridIcons[fallbackIndex % defaultGridIcons.length];
  }

  /// Grid cards always get a full icon row; bullets keep what they had.
  /// Missing slots are smart-matched from each point's keywords.
  static void fillIcons(Slide s) {
    if (s.layout != 'icongrid' && s.layout != 'bullets') return;
    if (s.points.isEmpty) return;
    final icons = s.icons ?? <String>[];
    if (icons.length >= s.points.length && icons.every((e) => e.isNotEmpty)) {
      return;
    }
    final filled = <String>[];
    for (var i = 0; i < s.points.length; i++) {
      filled.add(i < icons.length && icons[i].isNotEmpty
          ? icons[i]
          : iconForPoint(s.points[i], i));
    }
    s.icons = filled;
  }

  /// Structural fallbacks so a half-formed model card still renders well:
  /// stats parsed from "42%: label" points, steps from points, comparison
  /// columns split from points.
  static void normalizeStructure(Slide s) {
    s.variant = Slide.normVariant(s.variant);

    if ((s.layout == 'stats' || s.layout == 'bignumber') &&
        s.stats.isEmpty &&
        s.points.isNotEmpty) {
      s.stats = s.points.take(maxStats).map((p) {
        final m = RegExp(r'^([\d%+\$.\s\w]+)[:\-–]\s*(.+)$').firstMatch(p);
        if (m != null) {
          return {'value': m.group(1)!.trim(), 'label': m.group(2)!.trim()};
        }
        return {'value': '', 'label': p};
      }).toList();
    }

    if ((s.layout == 'timeline' || s.layout == 'process') &&
        s.steps.isEmpty &&
        s.points.isNotEmpty) {
      s.steps = s.points.take(maxSteps).map((p) {
        final m = RegExp(r'^(.{1,24}?)[:\-–]\s*(.+)$').firstMatch(p);
        if (m != null) {
          return {'label': m.group(1)!.trim(), 'sub': m.group(2)!.trim()};
        }
        return {'label': p, 'sub': ''};
      }).toList();
    }

    if (s.layout == 'faq' && s.steps.isEmpty && s.points.isNotEmpty) {
      // Prefer "Question? Answer" single lines (what the canvas parses);
      // fall back to alternating Q/A lines.
      final pairs = <Map<String, String>>[];
      // Single-line "Question? Answer" only when every '?' line carries
      // its answer after the '?'; otherwise lines alternate Q/A.
      final qLines = s.points.where((p) => p.contains('?')).toList();
      final singleLine = qLines.isNotEmpty &&
          qLines.every((p) => p.substring(p.indexOf('?') + 1).trim().isNotEmpty);
      if (singleLine) {
        for (final p in s.points) {
          final idx = p.indexOf('?');
          if (idx < 0) continue;
          pairs.add({
            'label': p.substring(0, idx + 1).trim(),
            'sub': p.substring(idx + 1).trim(),
          });
        }
      } else if (s.points.length >= 2) {
        String strip(String l) => l
            .replaceFirst(
                RegExp(r'^(q&a|q|a)\s*[:\-–]\s*', caseSensitive: false), '')
            .trim();
        var i = 0;
        while (i < s.points.length) {
          final q = strip(s.points[i]);
          final a = i + 1 < s.points.length ? strip(s.points[i + 1]) : '';
          if (q.isNotEmpty) pairs.add({'label': q, 'sub': a});
          i += 2;
        }
      }
      if (pairs.isNotEmpty) s.steps = pairs.take(maxSteps).toList();
    }

    if (s.layout == 'pricing' && s.tableData.isEmpty && s.columns.isNotEmpty) {
      // Plans as columns → table rows (header = plan names).
      final cols = s.columns;
      final width = cols.fold<int>(0, (a, c) => c.length > a ? c.length : a);
      s.tableData = [
        List<String>.from(s.columnsHeading),
        for (var r = 0; r < width; r++)
          [for (final c in cols) r < c.length ? c[r] : ''],
      ];
    }

    if (s.layout == 'comparison') {
      if (s.columns.length < 2 && s.points.length >= 2) {
        final mid = (s.points.length / 2).ceil();
        s.columns = [
          s.points.sublist(0, mid),
          s.points.sublist(mid),
        ];
      }
      while (s.columnsHeading.length < 2) {
        s.columnsHeading
            .add(s.columnsHeading.isEmpty ? 'Before' : 'After');
      }
      for (final c in s.columns) {
        if (c.length > 4) c.removeRange(4, c.length);
      }
    }
  }

  /// Deck-level quality audit (used by Audit Deck + polish). Returns
  /// human-readable issues; empty list means the deck is clean. Density
  /// and budget checks follow the text [amount] the deck was built with.
  static List<String> audit(List<Slide> slides, {String amount = 'Concise'}) {
    final issues = <String>[];
    if (slides.isEmpty) return issues;

    if (slides.first.layout != 'cover') {
      issues.add('Card 1 should be a cover (found "${slides.first.layout}").');
    }
    if (slides.last.layout != 'summary') {
      issues.add(
          'Last card should be a summary/closing (found "${slides.last.layout}").');
    }

    var repeated = 1;
    for (var i = 1; i < slides.length; i++) {
      repeated = slides[i].layout == slides[i - 1].layout ? repeated + 1 : 1;
      if (repeated >= 3) {
        issues.add(
            'Three "${slides[i].layout}" cards in a row (card ${i + 1}) — vary layouts.');
      }
      if (slides[i].points.length >
          budgetFor(slides[i].layout, amount: amount)) {
        issues.add(
            'Card ${i + 1} exceeds its point budget (${slides[i].points.length} points).');
      }
      final words = slides[i]
          .points
          .fold<int>(0, (n, p) => n + p.split(RegExp(r'\s+')).length);
      final ceiling = amountWordCeilings[amount] ?? 90;
      if (words > ceiling) {
        issues.add('Card ${i + 1} is too dense ($words words) — split it.');
      }
    }

    // Text fatigue: 4+ consecutive text-only cards without a visual break.
    var textRun = 0;
    const visual = {
      'split',
      'fullimage',
      'chart',
      'quote',
      'bignumber',
      'icongrid',
      'stats',
      'image'
    };
    for (final s in slides) {
      textRun = visual.contains(s.layout) ? 0 : textRun + 1;
      if (textRun >= 4) {
        issues.add(
            'Four or more cards in a row are pure text — add a visual break (chart, stats or image).');
        textRun = 0;
      }
    }
    return issues;
  }

  /// Applies safe structured fixes coming back from the AI audit:
  /// {"index": n, "action": "trim|layout|shorten_title", "value": "..."}.
  /// Unknown actions are ignored; indices are clamped.
  static int applyAuditFixes(List<Slide> slides, List<dynamic> fixes) {
    var applied = 0;
    for (final f in fixes) {
      if (f is! Map) continue;
      final idx = (f['index'] is num) ? (f['index'] as num).toInt() - 1 : -1;
      if (idx < 0 || idx >= slides.length) continue;
      final s = slides[idx];
      switch ((f['action'] ?? '').toString()) {
        case 'trim':
          enforceBudgets(s);
          applied++;
          break;
        case 'layout':
          s.layout = Slide.normLayout((f['value'] ?? '').toString());
          normalizeStructure(s);
          applied++;
          break;
        case 'shorten_title':
          final t = (f['value'] ?? '').toString().trim();
          if (t.isNotEmpty && t.length <= 60) {
            s.title = t;
            applied++;
          }
          break;
      }
    }
    assignVariantRhythm(slides, keepVariant: true);
    return applied;
  }
}
