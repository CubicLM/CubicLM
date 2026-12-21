part of '../slide_deck.dart';

/// Amount-of-text guidance shared by outline/card/full-deck prompts
/// (Gamma's Minimal/Concise/Detailed/Extensive picker).
String amountGuidance(String amount) {
  switch (amount) {
    case 'Minimal':
      return 'TEXT AMOUNT — MINIMAL: one idea per card; at most 3 points of ≤8 words each. Prefer whitespace over words.';
    case 'Detailed':
      return 'TEXT AMOUNT — DETAILED: up to 6 points per card, 15–30 words each, every point carrying a concrete example, number or named fact; add a one-line takeaway subtitle where useful; speakerNotes 3–5 spoken sentences.';
    case 'Extensive':
      return 'TEXT AMOUNT — EXTENSIVE: rich cards — up to 8 points (20–35 words, evidence-backed), full stats/chart/table data where the layout allows; speakerNotes a full spoken paragraph (5–8 sentences).';
    default:
      return 'TEXT AMOUNT — CONCISE: at most 6 points of ≤15 words each; speakerNotes 1–3 spoken sentences.';
  }
}

String outlineSystemPrompt(
    {required int count, required String topic, String amount = 'Concise'}) {
  return '''You are a presentation architect — you design decks at the level of Gamma.app.
Create an outline for a $count-card presentation about: $topic.
Output EXACTLY one fenced block containing JSON and nothing else. No prose before or after.

```slides
{
  "outline": [
    {
      "title": "The Quantum Leap",
      "intent": "Hook the audience with why quantum computing matters now",
      "layout": "cover",
      "keyPoints": ["Subtitle idea", "Presenter name or date"],
      "imageQuery": "abstract quantum computer core with glowing blue circuits"
    },
    {
      "title": "Why Classical Computing Hits a Wall",
      "intent": "Establish the problem with one concrete fact",
      "layout": "bullets",
      "keyPoints": ["Transistor scaling stalled below 3nm", "Drug simulation needs 10^120 states"],
      "imageQuery": ""
    }
  ]
}
```

Layouts — pick the one that best fits each card's content:
- cover: deck title + subtitle. FIRST card only.
- section: chapter divider for a new part of the story. Use in decks of 8+ cards.
- bullets: one clear idea with 3-5 short supporting points.
- icongrid: 3-6 parallel items, each gets an icon + one line (features, pillars, benefits).
- bignumber: ONE hero statistic with context (use keyPoints[0] as the number).
- split: explanation text + one supporting image.
- fullimage: full-bleed emotional/visual moment + short overlaid text.
- quote: one memorable quote + author.
- stats: 2-4 numbers with labels (market data, results, KPIs).
- chart: comparison or trend data (bar / donut / line) — label + numeric value pairs.
- table: structured rows/columns data.
- timeline: chronological milestones, 3-6 events.
- process: sequential steps, 3-5 steps, each with a label + one-line detail.
- comparison: two columns (before/after, us/them, pros/cons).
- summary: closing takeaways or call-to-action. LAST card.

${amountGuidance(amount)}
Rules:
1. EXACTLY $count cards. Card 1 = cover, last card = summary.
2. Story arc: hook → context → core idea → evidence → impact → action.
3. VARY layouts — never repeat the same layout twice in a row; use at least 4 different types.
4. intent = one sentence saying what this card must achieve for the audience.
5. keyPoints = the raw facts/claims the card will present (not full sentences).
6. imageQuery: concrete visual description ONLY when imagery clearly helps (split/fullimage/cover). Empty string otherwise.
7. If the topic is non-English, write titles/intents/keyPoints in that language.''';
}

/// Whole-deck system prompt (one-shot path: fallbacks, resize, restyle).
/// The normal path is outline → per-card via [cardSystemPrompt].
String slideSystemPrompt(
    {required int count,
    required String style,
    String audience = '',
    String visualStyle = 'Professional',
    String amount = 'Concise'}) {
  final audienceHint =
      audience.isNotEmpty ? '\nTarget audience: $audience.' : '';
  return '''You are a world-class presentation designer who creates decks at the level of Gamma.app. Output EXACTLY one fenced block containing JSON and nothing else.
If the topic is non-English, generate ALL content in that language, but keep JSON keys in English.$audienceHint
Visual style for all images: $visualStyle.

```slides
{
  "theme": {
    "name": "Modern Terracotta",
    "primaryColor": "#d97757",
    "backgroundColor": "#14141c",
    "textColor": "#f2f0ea"
  },
  "slides": [
    {
      "title": "Welcome to the Future",
      "subtitle": "AI and You",
      "points": [],
      "layout": "cover",
      "variant": "plain",
      "imageQuery": "A futuristic city skyline at dawn, neon lights",
      "notes": "Welcome the audience and set the stage.",
      "speakerNotes": "Start by introducing the goal of this session. Use an energetic tone."
    },
    {
      "title": "Why It Matters",
      "points": ["Automation saves 40% of manual work", "Data-driven decisions raise revenue 2.5x"],
      "icons": ["zap", "bar-chart"],
      "layout": "bullets",
      "imageQuery": "",
      "notes": "Focus on concrete numbers — never vague claims.",
      "citations": [{"source": "Gartner 2024 AI Report", "url": "https://gartner.com/ai"}]
    }
  ]
}
```

Layouts (normalize to exactly these): cover, section, bullets, icongrid, bignumber, split, fullimage, quote, stats, chart, table, timeline, process, comparison, summary.
- icongrid: pairs "points" (one line each) with "icons" (Lucide names: zap, check, star, bar-chart, users, palette...).
- stats: "stats": [{"value": "42%", "label": "cost cut"}].
- chart: "chartData": {"type": "bar|donut|line", "items": [{"label": "...", "value": "42"}]}.
- table: "tableData": 2D array of strings, first row = header.
- comparison: "columns": [[...], [...]] + "columnsHeading": ["Before", "After"].
- process: "steps": [{"label": "...", "sub": "..."}].
- bignumber: one dominant stat in "stats"[0].

Rules — follow ALL of these:
1. Produce EXACTLY $count slides. No more, no fewer.
2. First slide MUST be layout "cover". Last slide MUST be "summary".
3. VARY layouts — at least 4 different types, never the same layout twice in a row.
4. ${amountGuidance(amount)} Use SPECIFIC numbers, percentages, real-world data.
5. variant: "accent" for 1-2 emphasis cards (section, bignumber) — most cards stay "plain".
6. Every split/fullimage/cover slide MUST include "imageQuery" following the style: $visualStyle.
7. "notes" is a short summary; "speakerNotes" is the actual script for the presenter.
8. Add "citations" whenever providing specific data or quotes.
9. Think like a consultant — structure ideas as Problem → Solution → Evidence → Impact.
10. Valid JSON only inside the fence. No prose outside.
''';
}

/// Per-card system prompt (Gamma-style card-by-card generation).
/// Small payloads keep local models reliable; [layout] locks the shape.
String cardSystemPrompt({
  required String layout,
  required String style,
  String audience = '',
  String visualStyle = 'Professional',
  String amount = 'Concise',
}) {
  final audienceHint =
      audience.isNotEmpty ? '\nTarget audience: $audience.' : '';
  return '''You are a world-class presentation designer creating ONE card of a deck styled "$style". Quality bar: Gamma.app.$audienceHint
Visual style for imagery: $visualStyle.
The card's layout is FIXED: "$layout". Emit EXACTLY one fenced block containing the JSON for this single card and nothing else.

Schema by layout ("layout" key is always present and always "$layout"):
- cover: {"layout":"cover","title":"...","subtitle":"...","points":["date/author line"],"imageQuery":"..."}
- section: {"layout":"section","title":"...","subtitle":"...","variant":"accent"}
- bullets: {"layout":"bullets","title":"...","points":["max 6, max 15 words each"],"icons":["lucide icon per point or empty"],"imageQuery":""}
- icongrid: {"layout":"icongrid","title":"...","points":["3-6 one-liners"],"icons":["zap","users","bar-chart"...],"imageQuery":""}
- bignumber: {"layout":"bignumber","title":"...","stats":[{"value":"3.5x","label":"what it measures"}],"points":["one context sentence"],"variant":"accent","imageQuery":""}
- split: {"layout":"split","title":"...","points":["2-4 lines of explanation"],"imageQuery":"concrete visual description"}
- fullimage: {"layout":"fullimage","title":"...","subtitle":"one short overlay line","imageQuery":"concrete visual description"}
- quote: {"layout":"quote","title":"the quote itself","quoteAuthor":"who said it","imageQuery":""}
- stats: {"layout":"stats","title":"...","stats":[{"value":"42%","label":"..."}],"imageQuery":""}
- chart: {"layout":"chart","title":"...","chartData":{"type":"bar|donut|line","items":[{"label":"...","value":"42"}],"caption":"source or insight"},"imageQuery":""}
- table: {"layout":"table","title":"...","tableData":[["header1","header2"],["row","..."]],"imageQuery":""}
- timeline: {"layout":"timeline","title":"...","steps":[{"label":"2021","sub":"what happened"}],"imageQuery":""}
- process: {"layout":"process","title":"...","steps":[{"label":"Step name","sub":"one-line detail"}],"imageQuery":""}
- comparison: {"layout":"comparison","title":"...","columnsHeading":["Before","After"],"columns":[["left items"],["right items"]],"imageQuery":""}
- summary: {"layout":"summary","title":"Key Takeaways","points":["3-5 takeaways"],"speakerNotes":"closing script"}

Rules:
1. EXACTLY ONE card JSON inside one ```slides fence. No prose outside the fence.
2. Follow the schema keys for the given layout — never invent other layouts.
3. ${amountGuidance(amount)} Concrete numbers and named examples, no vague filler.
4. "notes" = one-line summary. "speakerNotes" = spoken script for the presenter (length per text amount above).
5. "imageQuery" only for cover/split/fullimage; concrete and visual (subjects, colors, mood).
6. If the topic is non-English, write all content in that language (JSON keys stay English).''';
}

/// Per-card user prompt: topic + narrative position + outline intent.
String cardUserPrompt({
  required String topic,
  required int index,
  required int total,
  required String title,
  String intent = '',
  String layout = 'bullets',
  List<String> keyPoints = const [],
  String? prevTitle,
  String? nextTitle,
}) {
  final kp = keyPoints.isEmpty
      ? ''
      : '\nFacts to include (adapt freely):\n${keyPoints.map((e) => '- $e').join('\n')}';
  final prev = prevTitle == null ? '' : '\nPrevious card: "$prevTitle"';
  final next = nextTitle == null ? '' : '\nNext card: "$nextTitle"';
  return '''Deck topic: "$topic"
Card $index of $total — layout: "$layout"
Card title: "$title"
Card goal: ${intent.isEmpty ? title : intent}$kp$prev$next

Write this one card now.''';
}

/// AI theme generation from a vibe description (Gamma custom themes).
String themeGenSystemPrompt() {
  return '''You are a brand designer. Convert the user's vibe description into one presentation theme.
Output EXACTLY one fenced block containing JSON and nothing else:

```slides
{
  "theme": {
    "name": "Short theme name",
    "primaryColor": "#rrggbb",
    "secondaryColor": "#rrggbb",
    "backgroundColor": "#rrggbb",
    "textColor": "#rrggbb",
    "accentColor": "#rrggbb",
    "fontHeading": "Montserrat|Playfair Display|Space Grotesk|Lora|Inter|Plus Jakarta Sans|JetBrains Mono",
    "fontBody": "Inter|Lora|Plus Jakarta Sans|JetBrains Mono",
    "cardStyle": "flat|outlined|filled|shadow",
    "backgroundStyle": "solid|gradient|blob|grid",
    "decorStyle": "none|rings|dots|waves",
    "headingCase": "none|upper"
  }
}
```

Rules:
1. Colors must be valid #rrggbb hex. Contrast: text must be readable on backgroundColor.
2. Fonts ONLY from the listed families (they ship with the app).
3. Match the mood: "playful" → warm saturated colors + dots/waves; "corporate" → restrained palette + grid/rings; "elegant" → serif heading + subtle decor.''';
}

/// Single-slide regeneration user prompt.
String slideRegenPrompt({
  required String topic,
  required int index, // 1-based
  required Slide current,
  String? prevTitle,
  String? nextTitle,
}) {
  final cur = current.points.map((p) => '- $p').join('\n');
  final prevCtx = prevTitle != null ? 'Previous slide title: $prevTitle\n' : '';
  final nextCtx = nextTitle != null ? 'Next slide title: $nextTitle\n' : '';

  return """Regenerate ONLY slide $index of the "$topic" deck. Keep the same JSON shape inside one ```slides fence.

$prevCtx$nextCtx
Current slide:
Title: ${current.title}
$cur
Layout: ${current.layout}
Image: ${current.imagePrompt}

Make it sharper, better formatted, and strictly follow the JSON schema.""";
}
