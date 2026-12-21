part of '../slide_deck.dart';

class SlideDeckTheme {
  final String name;
  final String primaryColor;
  final String secondaryColor;
  final String backgroundColor;
  final String textColor;
  final String accentColor;
  final String fontHeading;
  final String fontBody;
  final List<int>? logoBytes;

  /// Deck-wide design tokens (Gamma theme-pack style). All optional with
  /// safe defaults so v1 themes keep loading.
  final String cardStyle; // flat | outlined | filled | shadow
  final String backgroundStyle; // solid | gradient | blob | grid
  final String decorStyle; // none | rings | dots | waves
  final String headingCase; // none | upper
  final double cardRadius;

  static const defaultCardStyle = 'outlined';
  static const defaultBackgroundStyle = 'gradient';
  static const defaultDecorStyle = 'rings';
  static const defaultHeadingCase = 'none';
  static const defaultCardRadius = 14.0;

  SlideDeckTheme({
    required this.name,
    required this.primaryColor,
    required this.secondaryColor,
    required this.backgroundColor,
    required this.textColor,
    required this.accentColor,
    required this.fontHeading,
    required this.fontBody,
    this.logoBytes,
    this.cardStyle = defaultCardStyle,
    this.backgroundStyle = defaultBackgroundStyle,
    this.decorStyle = defaultDecorStyle,
    this.headingCase = defaultHeadingCase,
    this.cardRadius = defaultCardRadius,
  });

  factory SlideDeckTheme.fromMap(Map m) => SlideDeckTheme(
        name: (m['name'] ?? 'Modern').toString(),
        primaryColor: (m['primaryColor'] ?? '#d97757').toString(),
        secondaryColor: (m['secondaryColor'] ?? '#4ade80').toString(),
        backgroundColor: (m['backgroundColor'] ?? '#14141c').toString(),
        textColor: (m['textColor'] ?? '#f2f0ea').toString(),
        accentColor: (m['accentColor'] ?? '#d97757').toString(),
        fontHeading: (m['fontHeading'] ?? 'Plus Jakarta Sans').toString(),
        fontBody: (m['fontBody'] ?? 'Plus Jakarta Sans').toString(),
        logoBytes: m['logoBytes'] is List ? List<int>.from(m['logoBytes'] as List) : null,
        cardStyle: (m['cardStyle'] ?? defaultCardStyle).toString(),
        backgroundStyle: (m['backgroundStyle'] ?? defaultBackgroundStyle).toString(),
        decorStyle: (m['decorStyle'] ?? defaultDecorStyle).toString(),
        headingCase: (m['headingCase'] ?? defaultHeadingCase).toString(),
        cardRadius: (m['cardRadius'] is num)
            ? (m['cardRadius'] as num).toDouble()
            : defaultCardRadius,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'primaryColor': primaryColor,
        'secondaryColor': secondaryColor,
        'backgroundColor': backgroundColor,
        'textColor': textColor,
        'accentColor': accentColor,
        'fontHeading': fontHeading,
        'fontBody': fontBody,
        'logoBytes': logoBytes,
        'cardStyle': cardStyle,
        'backgroundStyle': backgroundStyle,
        'decorStyle': decorStyle,
        'headingCase': headingCase,
        'cardRadius': cardRadius,
      };

  /// Copy with overrides (used by theme AI + preset application).
  SlideDeckTheme copyWith({
    String? name,
    String? primaryColor,
    String? secondaryColor,
    String? backgroundColor,
    String? textColor,
    String? accentColor,
    String? fontHeading,
    String? fontBody,
    List<int>? logoBytes,
    String? cardStyle,
    String? backgroundStyle,
    String? decorStyle,
    String? headingCase,
    double? cardRadius,
  }) =>
      SlideDeckTheme(
        name: name ?? this.name,
        primaryColor: primaryColor ?? this.primaryColor,
        secondaryColor: secondaryColor ?? this.secondaryColor,
        backgroundColor: backgroundColor ?? this.backgroundColor,
        textColor: textColor ?? this.textColor,
        accentColor: accentColor ?? this.accentColor,
        fontHeading: fontHeading ?? this.fontHeading,
        fontBody: fontBody ?? this.fontBody,
        logoBytes: logoBytes ?? this.logoBytes,
        cardStyle: cardStyle ?? this.cardStyle,
        backgroundStyle: backgroundStyle ?? this.backgroundStyle,
        decorStyle: decorStyle ?? this.decorStyle,
        headingCase: headingCase ?? this.headingCase,
        cardRadius: cardRadius ?? this.cardRadius,
      );
}

/// Curated one-click themes. Applied instantly (no AI regen) via
/// [SlideDeckController.applyThemePreset] — content untouched, only the
/// palette + fonts change. First entry is the default deck theme.
class SlideThemePresets {
  SlideThemePresets._();

  static final List<SlideDeckTheme> all = [
    SlideDeckTheme(
      name: 'Modern Terracotta',
      primaryColor: '#d97757',
      secondaryColor: '#4ade80',
      backgroundColor: '#14141c',
      textColor: '#f2f0ea',
      accentColor: '#d97757',
      fontHeading: 'Plus Jakarta Sans',
      fontBody: 'Plus Jakarta Sans',
      cardStyle: 'outlined',
      backgroundStyle: 'gradient',
      decorStyle: 'rings',
    ),
    SlideDeckTheme(
      name: 'Forest',
      primaryColor: '#4ade80',
      secondaryColor: '#d97757',
      backgroundColor: '#0f1a14',
      textColor: '#eef5ee',
      accentColor: '#4ade80',
      fontHeading: 'Plus Jakarta Sans',
      fontBody: 'Plus Jakarta Sans',
      cardStyle: 'filled',
      backgroundStyle: 'solid',
      decorStyle: 'dots',
    ),
    SlideDeckTheme(
      name: 'Ocean',
      primaryColor: '#60a5fa',
      secondaryColor: '#4ade80',
      backgroundColor: '#0e1626',
      textColor: '#eaf2fd',
      accentColor: '#60a5fa',
      fontHeading: 'Space Grotesk',
      fontBody: 'Inter',
      cardStyle: 'shadow',
      backgroundStyle: 'gradient',
      decorStyle: 'waves',
    ),
    SlideDeckTheme(
      name: 'Royal',
      primaryColor: '#a78bfa',
      secondaryColor: '#f0abfc',
      backgroundColor: '#171226',
      textColor: '#f1ecfd',
      accentColor: '#a78bfa',
      fontHeading: 'Montserrat',
      fontBody: 'Inter',
      cardStyle: 'shadow',
      backgroundStyle: 'blob',
      decorStyle: 'rings',
    ),
    SlideDeckTheme(
      name: 'Midnight Gold',
      primaryColor: '#eab308',
      secondaryColor: '#f97316',
      backgroundColor: '#12100a',
      textColor: '#faf5e9',
      accentColor: '#eab308',
      fontHeading: 'Playfair Display',
      fontBody: 'Inter',
      cardStyle: 'outlined',
      backgroundStyle: 'solid',
      decorStyle: 'rings',
    ),
    SlideDeckTheme(
      name: 'Paper',
      primaryColor: '#c2410c',
      secondaryColor: '#0d9488',
      backgroundColor: '#faf7f2',
      textColor: '#1c1917',
      accentColor: '#c2410c',
      fontHeading: 'Lora',
      fontBody: 'Inter',
      cardStyle: 'filled',
      backgroundStyle: 'grid',
      decorStyle: 'none',
    ),
    SlideDeckTheme(
      name: 'Mint',
      primaryColor: '#059669',
      secondaryColor: '#0ea5e9',
      backgroundColor: '#f0fdf4',
      textColor: '#052e16',
      accentColor: '#059669',
      fontHeading: 'Montserrat',
      fontBody: 'Inter',
      cardStyle: 'filled',
      backgroundStyle: 'solid',
      decorStyle: 'dots',
    ),
    SlideDeckTheme(
      name: 'Sunset',
      primaryColor: '#fb7185',
      secondaryColor: '#fbbf24',
      backgroundColor: '#1c0f14',
      textColor: '#fbe9e7',
      accentColor: '#fb7185',
      fontHeading: 'Space Grotesk',
      fontBody: 'Inter',
      cardStyle: 'shadow',
      backgroundStyle: 'blob',
      decorStyle: 'waves',
    ),
    SlideDeckTheme(
      name: 'Mono Ink',
      primaryColor: '#e5e5e5',
      secondaryColor: '#a3a3a3',
      backgroundColor: '#0a0a0a',
      textColor: '#e5e5e5',
      accentColor: '#e5e5e5',
      fontHeading: 'JetBrains Mono',
      fontBody: 'JetBrains Mono',
      cardStyle: 'outlined',
      backgroundStyle: 'grid',
      decorStyle: 'none',
      headingCase: 'upper',
    ),
    SlideDeckTheme(
      name: 'Lavender',
      primaryColor: '#7c3aed',
      secondaryColor: '#db2777',
      backgroundColor: '#f5f3ff',
      textColor: '#2e1065',
      accentColor: '#7c3aed',
      fontHeading: 'Montserrat',
      fontBody: 'Inter',
      cardStyle: 'filled',
      backgroundStyle: 'gradient',
      decorStyle: 'dots',
    ),
  ];

  static List<String> get names => [for (final t in all) t.name];

  /// Case-insensitive lookup; falls back to the default (first) preset.
  static SlideDeckTheme byName(String name) {
    final q = name.trim().toLowerCase();
    for (final t in all) {
      if (t.name.toLowerCase() == q) return t;
    }
    return all.first;
  }
}

/// Extract the fenced ```slides (or ```json holding "slides") payload.
String? extractSlidesJson(String raw) {
  // Strip <think> tags first
  var text = raw.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '').trim();

  final fence = RegExp(r'```(\w*)\n([\s\S]*?)```');
  for (final m in fence.allMatches(text)) {
    final tag = (m.group(1) ?? '').toLowerCase();
    final body = (m.group(2) ?? '').trim();
    if (tag == 'slides' || tag == 'json' || tag.isEmpty) {
      if (body.contains('"slides"') ||
          body.startsWith('[') ||
          body.startsWith('{')) {
        return body;
      }
    }
  }

  final t = text.trim();
  return t.isEmpty ? null : t;
}
