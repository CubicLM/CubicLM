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

  /// Grid cards always get a full icon row; bullets keep what they had.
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
          : defaultGridIcons[i % defaultGridIcons.length]);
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
