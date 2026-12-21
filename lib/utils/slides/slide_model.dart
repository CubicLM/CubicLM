part of '../slide_deck.dart';

/// One slide. [imageBytes] is filled post-generation (never from the model).
class Slide {
  String title;
  String subtitle;
  List<String> points;
  /// List of icon names matching point indices.
  List<String>? icons;
  String
      layout; // cover | section | bullets | icongrid | bignumber | split | fullimage | quote | stats | chart | table | timeline | process | comparison | summary
  String imagePrompt;
  String notes;
  List<int>? imageBytes;
  String? imageUrl;
  List<int>? audioBytes;
  String? backgroundUrl;

  /// Gamma-style card variant: plain | accent (primary-filled) | dark
  /// (inverted) | soft (tinted). Assigned by the design pass, model can
  /// request one.
  String variant;

  /// Column headings for comparison layouts, e.g. ["Before", "After"].
  List<String> columnsHeading;

  /// Process steps: {"label": "...", "sub": "..."}.
  List<Map<String, String>> steps;

  /// Where the resolved image came from:
  /// none | sd | stock | manual | placeholder.
  String imageSource;

  /// 1-based number among section cards in the deck (0 = unset). Set by
  /// the design pass; drives the ghost numeral on section layouts.
  int sectionNo;

  /// License credit that must travel with a stock photo
  /// (e.g. `"Tide"` by Ann is licensed under CC BY 2.0). Null for
  /// AI-generated, manual or placeholder imagery.
  String? imageCredit;

  /// List of interactive widgets: {"type": "poll|form", "data": {...}}
  List<Map<String, dynamic>> widgets;

  String quoteAuthor;
  List<List<String>> columns;
  List<Map<String, String>> stats;

  /// Table data: List of rows, where each row is a list of strings.
  List<List<String>> tableData;

  /// Chart data: { "type": "bar|donut|line", "items": [{"label": "...", "value": "42"}] }
  Map<String, dynamic> chartData;

  /// Media embed URL (YouTube, Loom, etc.)
  String? embedUrl;

  /// Image styling mask: circle | hexagon | squircle | none
  String imageMask;

  /// Diagram data: Mermaid syntax string.
  String? diagram;

  /// Citations for the data in the slide.
  List<Citation> citations;

  /// Speaker notes for the presenter.
  String speakerNotes;

  /// Per-element entry animations (Present mode + free-layout preview):
  /// none | fade | slideUp | zoom. Stagger spaces elements apart.
  String titleAnim;
  String bodyAnim;
  String imageAnim;
  int animStaggerMs;

  /// Pattern overlay style: none | dots | grid | mesh
  String patternStyle;

  /// Background overlay effect: none | gradient | glass
  String backgroundOverlay;

  /// Freehand layout mode: boxes move/scale freely on the canvas.
  /// Offsets are fractions of canvas size (0.05 = 5% right/down).
  bool freeLayout;
  double tDx;
  double tDy;
  double tS;
  double bDx;
  double bDy;
  double bS;
  double iDx;
  double iDy;
  double iS;

  Slide({
    required this.title,
    this.subtitle = '',
    List<String>? points,
    this.icons,
    String? layout,
    String? imagePrompt,
    String? notes,
    this.imageBytes,
    this.imageUrl,
    this.backgroundUrl,
    this.audioBytes,
    this.embedUrl,
    this.imageMask = 'none',
    this.variant = 'plain',
    this.patternStyle = 'none',
    this.backgroundOverlay = 'none',
    List<String>? columnsHeading,
    List<Map<String, String>>? steps,
    this.imageSource = 'none',
    this.imageCredit,
    this.sectionNo = 0,
    List<Map<String, dynamic>>? widgets,
    this.quoteAuthor = '',
    List<List<String>>? columns,
    List<Map<String, String>>? stats,
    List<List<String>>? tableData,
    Map<String, dynamic>? chartData,
    this.diagram,
    List<Citation>? citations,
    this.speakerNotes = '',
    this.titleAnim = 'none',
    this.bodyAnim = 'none',
    this.imageAnim = 'none',
    this.animStaggerMs = 120,
    this.freeLayout = false,
    this.tDx = 0,
    this.tDy = 0,
    this.tS = 1,
    this.bDx = 0,
    this.bDy = 0,
    this.bS = 1,
    this.iDx = 0,
    this.iDy = 0,
    this.iS = 1,
  })  : points = points ?? [],
        columns = columns ?? [],
        columnsHeading = columnsHeading ?? [],
        steps = steps ?? [],
        stats = stats ?? [],
        tableData = tableData ?? [],
        chartData = chartData ?? {},
        citations = citations ?? [],
        widgets = widgets ?? [],
        layout = _normLayout(layout),
        imagePrompt = imagePrompt ?? '',
        notes = notes ?? '';

  static const validLayouts = {
    'cover',
    'title',
    'section',
    'bullets',
    'icongrid',
    'bignumber',
    'split',
    'image',
    'fullimage',
    'quote',
    'stats',
    'chart',
    'table',
    'timeline',
    'process',
    'comparison',
    'summary',
    'team',
    'pricing',
    'faq',
    'showcase',
  };

  static const knownVariants = {'plain', 'accent', 'dark', 'soft'};

  /// v1/v2 aliases → normalized layout. Old decks and sloppy model output
  /// both flow through here so the renderer only ever sees v2 names.
  static const _layoutAliases = {
    'cards': 'icongrid',
    'grid': 'icongrid',
    'gallery': 'fullimage',
    'photo': 'fullimage',
    'number': 'bignumber',
    'bignum': 'bignumber',
    'steps': 'process',
    'twocolumn': 'comparison',
    'columns': 'comparison',
    'diagram': 'process',
    'cta': 'summary',
    'closing': 'summary',
    'people': 'team',
    'members': 'team',
    'prices': 'pricing',
    'plans': 'pricing',
    'questions': 'faq',
    'product': 'showcase',
  };

  static String _normLayout(String? l) => normLayout(l);

  /// Public normalization used by the design pass and editor.
  static String normLayout(String? l) {
    final v = (l ?? '').trim().toLowerCase().replaceAll(RegExp(r'[\s_-]'), '');
    if (validLayouts.contains(v)) return v;
    final alias = _layoutAliases[v];
    if (alias != null) return alias;
    return 'bullets';
  }

  static String normVariant(String? v) {
    final x = (v ?? '').trim().toLowerCase();
    return knownVariants.contains(x) ? x : 'plain';
  }

  factory Slide.fromMap(Map m) {
    List<List<String>> cols = [];
    if (m['columns'] is List) {
      for (final c in (m['columns'] as List)) {
        if (c is List) cols.add(c.map((e) => e.toString()).toList());
      }
    }
    List<Map<String, String>> sts = [];
    if (m['stats'] is List) {
      for (final s in (m['stats'] as List)) {
        if (s is Map) {
          sts.add({
            'value': (s['value'] ?? '').toString(),
            'label': (s['label'] ?? '').toString(),
          });
        }
      }
    }
    Map<String, dynamic> chart = {};
    if (m['chartData'] is Map) {
      chart = Map<String, dynamic>.from(m['chartData'] as Map);
    }

    List<Citation> cits = [];
    if (m['citations'] is List) {
      for (final c in (m['citations'] as List)) {
        if (c is Map) cits.add(Citation.fromMap(c));
      }
    }

    List<List<String>> tbl = [];
    if (m['tableData'] is List) {
      for (final r in (m['tableData'] as List)) {
        if (r is List) tbl.add(r.map((e) => e.toString()).toList());
      }
    }

    List<String> colHeadings = [];
    if (m['columnsHeading'] is List) {
      colHeadings =
          (m['columnsHeading'] as List).map((e) => e.toString()).toList();
    }

    List<Map<String, String>> stps = [];
    if (m['steps'] is List) {
      for (final s in (m['steps'] as List)) {
        if (s is Map) {
          stps.add({
            'label': (s['label'] ?? s['title'] ?? '').toString(),
            'sub': (s['sub'] ?? s['description'] ?? '').toString(),
          });
        }
      }
    }

    return Slide(
      title: (m['title'] ?? '').toString(),
      subtitle: (m['subtitle'] ?? '').toString(),
      points: (m['points'] is List)
          ? (m['points'] as List).map((e) => e.toString()).toList()
          : [],
      icons: (m['icons'] is List)
          ? (m['icons'] as List).map((e) => e.toString()).toList()
          : null,
      layout: (m['layout'] ?? '').toString(),
      imagePrompt: (m['imagePrompt'] ?? m['imageQuery'] ?? '').toString(),
      notes: (m['notes'] ?? '').toString(),
      quoteAuthor: (m['quoteAuthor'] ?? '').toString(),
      columns: cols,
      columnsHeading: colHeadings,
      steps: stps,
      variant: (m['variant'] ?? 'plain').toString(),
      patternStyle: (m['patternStyle'] ?? 'none').toString(),
      backgroundOverlay: (m['backgroundOverlay'] ?? 'none').toString(),
      imageSource: (m['imageSource'] ?? 'none').toString(),
      imageCredit: m['imageCredit']?.toString(),
      sectionNo: (m['sectionNo'] is num) ? (m['sectionNo'] as num).toInt() : 0,
      stats: sts,
      tableData: tbl,
      chartData: chart,
      diagram: (m['diagram'] ?? '').toString(),
      citations: cits,
      speakerNotes: (m['speakerNotes'] ?? '').toString(),
      titleAnim: (m['titleAnim'] ?? 'none').toString(),
      bodyAnim: (m['bodyAnim'] ?? 'none').toString(),
      imageAnim: (m['imageAnim'] ?? 'none').toString(),
      animStaggerMs: (m['animStaggerMs'] is num)
          ? (m['animStaggerMs'] as num).toInt()
          : 120,
      imageUrl: m['imageUrl']?.toString(),
      backgroundUrl: m['backgroundUrl']?.toString(),
      embedUrl: m['embedUrl']?.toString(),
      imageMask: (m['imageMask'] ?? 'none').toString(),
      freeLayout: m['freeLayout'] == true,
      tDx: _num(m['tDx']),
      tDy: _num(m['tDy']),
      tS: _num(m['tS'], 1),
      bDx: _num(m['bDx']),
      bDy: _num(m['bDy']),
      bS: _num(m['bS'], 1),
      iDx: _num(m['iDx']),
      iDy: _num(m['iDy']),
      iS: _num(m['iS'], 1),
      widgets: (m['widgets'] is List)
          ? (m['widgets'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : [],
    );
  }

  static double _num(dynamic v, [double fallback = 0]) =>
      v is num ? v.toDouble() : fallback;

  Map<String, dynamic> toMap() => {
        'title': title,
        'subtitle': subtitle,
        'points': points,
        'icons': icons,
        'layout': layout,
        'imagePrompt': imagePrompt,
        'notes': notes,
        'quoteAuthor': quoteAuthor,
        'columns': columns,
        'columnsHeading': columnsHeading,
        'steps': steps,
        'variant': variant,
        'patternStyle': patternStyle,
        'backgroundOverlay': backgroundOverlay,
        'imageSource': imageSource,
        'imageCredit': imageCredit,
        'sectionNo': sectionNo,
        'freeLayout': freeLayout,
        'tDx': tDx,
        'tDy': tDy,
        'tS': tS,
        'bDx': bDx,
        'bDy': bDy,
        'bS': bS,
        'iDx': iDx,
        'iDy': iDy,
        'iS': iS,
        'stats': stats,
        'tableData': tableData,
        'chartData': chartData,
        'diagram': diagram,
        'citations': citations.map((e) => e.toMap()).toList(),
        'speakerNotes': speakerNotes,
        'titleAnim': titleAnim,
        'bodyAnim': bodyAnim,
        'imageAnim': imageAnim,
        'animStaggerMs': animStaggerMs,
        'imageUrl': imageUrl,
        'backgroundUrl': backgroundUrl,
        'embedUrl': embedUrl,
        'imageMask': imageMask,
        'widgets': widgets,
      };

  bool get wantsImage =>
      layout == 'split' ||
      layout == 'fullimage' ||
      imagePrompt.trim().isNotEmpty ||
      (imageUrl != null && imageUrl!.isNotEmpty);

  /// Accent / dark cards invert text colors in the renderer.
  bool get hasFilledVariant => variant == 'accent' || variant == 'dark';
}

class Citation {
  final String source;
  final String? url;

  Citation({required this.source, this.url});

  factory Citation.fromMap(Map m) => Citation(
        source: (m['source'] ?? '').toString(),
        url: m['url']?.toString(),
      );

  Map<String, dynamic> toMap() => {
        'source': source,
        'url': url,
      };
}

class SlideOutline {
  String title;
  String description;
  String layout;
  List<String> keyPoints;

  /// What this card must communicate (design intent for card generation).
  String intent;

  /// What imagery the card should show (feeds imagePrompt).
  String imageQuery;

  SlideOutline({
    required this.title,
    this.description = '',
    this.layout = 'bullets',
    this.intent = '',
    this.imageQuery = '',
    List<String>? keyPoints,
  }) : keyPoints = keyPoints ?? [];

  factory SlideOutline.fromMap(Map m) => SlideOutline(
        title: (m['title'] ?? '').toString(),
        description: (m['description'] ?? m['intent'] ?? '').toString(),
        layout: (m['layout'] ?? 'bullets').toString(),
        intent: (m['intent'] ?? '').toString(),
        imageQuery: (m['imageQuery'] ?? m['imagePrompt'] ?? '').toString(),
        keyPoints: (m['keyPoints'] is List)
            ? (m['keyPoints'] as List).map((e) => e.toString()).toList()
            : [],
      );

  Map<String, dynamic> toMap() => {
        'title': title,
        'description': description,
        'layout': layout,
        'intent': intent,
        'imageQuery': imageQuery,
        'keyPoints': keyPoints,
      };
}
