part of '../slide_deck.dart';

/// Parse model output into slides. Never throws, never empty on valid-ish
/// input (falls back to one slide with the raw text).
List<Slide> parseSlides(String raw, {SlideDeckTheme? outTheme}) {
  var text = raw.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '').trim();
  final out = <Slide>[];
  try {
    String? payload = extractSlidesJson(text);
    if (payload != null) {
      // Robust partial JSON repair
      payload = _repairJson(payload);
      
      final decoded = jsonDecode(payload);
      if (decoded is Map && decoded['theme'] is Map && outTheme != null) {
        // Potentially update theme if needed, but here we just note it
      }
      final list = decoded is Map
          ? decoded['slides']
          : (decoded is List ? decoded : null);
      if (list is List) {
        for (final s in list.whereType<Map>()) {
          final slide = Slide.fromMap(s);
          if (slide.title.trim().isEmpty &&
              slide.points.isEmpty &&
              slide.imagePrompt.trim().isEmpty) {
            continue;
          }
          out.add(slide);
        }
      }
      if (out.isNotEmpty) return out;
    }
  } catch (_) {}
  // Markdown fallback
  return _parseMarkdownSlides(text);
}

String _repairJson(String s) {
  s = s.trim();
  if (s.isEmpty) return '';

  int openBraces = 0;
  int openBrackets = 0;
  bool inString = false;
  bool escape = false;
  
  StringBuffer sb = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    var c = s[i];
    sb.write(c);
    if (escape) {
      escape = false;
      continue;
    }
    if (c == '\\') {
      escape = true;
    } else if (c == '"') {
      inString = !inString;
    } else if (!inString) {
      if (c == '{') openBraces++;
      if (c == '}') openBraces--;
      if (c == '[') openBrackets++;
      if (c == ']') openBrackets--;
    }
  }

  String res = sb.toString();
  if (inString) res += '"';
  
  // Clean up trailing commas before closing
  res = res.trim();
  while (res.endsWith(',')) {
    res = res.substring(0, res.length - 1).trim();
  }

  while (openBrackets > 0) {
    res += ']';
    openBrackets--;
  }
  while (openBraces > 0) {
    res += '}';
    openBraces--;
  }
  return res;
}

List<Slide> _parseMarkdownSlides(String raw) {
  var text = raw.replaceAll(RegExp(r'```[\s\S]*?```'), '').trim();
  if (text.isEmpty) {
    return [Slide(title: 'Untitled', points: [])];
  }
  final chunks = text
      .split(RegExp(r'^\s*---+\s*$', multiLine: true))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  final slides = <Slide>[];
  for (final chunk in chunks) {
    String title = '';
    final points = <String>[];
    String layout = 'bullets';
    List<Map<String, String>> stats = [];
    String quoteAuthor = '';

    for (final line in chunk.split('\n')) {
      final t = line.trim();
      if (t.isEmpty) continue;
      if (title.isEmpty && (t.startsWith('#'))) {
        title = t.replaceAll(RegExp(r'^#+\s*'), '');
      } else if (t.startsWith('>')) {
        layout = 'quote';
        final quoteText = t.replaceFirst(RegExp(r'^>\s*'), '');
        if (quoteText.startsWith('-')) {
          quoteAuthor = quoteText.substring(1).trim();
        } else {
          points.add(quoteText);
        }
      } else if (t.startsWith(RegExp(r'^\d+[\.\)]\s+'))) {
        layout = 'stats';
        points.add(t);
      } else if (t.startsWith(RegExp(r'[-*•]\s+'))) {
        points.add(t.replaceFirst(RegExp(r'^[-*•]\s+'), ''));
      } else if (title.isEmpty) {
        title = t.length > 80 ? '${t.substring(0, 80)}…' : t;
      } else {
        points.add(t);
      }
    }
    if (title.isEmpty && points.isEmpty) continue;
    slides.add(Slide(
      title: title.isEmpty ? 'Untitled' : title,
      points: points,
      layout: layout,
      quoteAuthor: quoteAuthor,
      stats: stats,
    ));
  }
  if (slides.isEmpty) {
    return [
      Slide(title: 'Untitled', points: [text])
    ];
  }
  return slides;
}

/// System prompt for deck generation. [count] slides, [style] tone,
/// [audience] optional target audience (e.g. "investors", "students").
List<SlideOutline> parseOutline(String raw) {
  var text = raw.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '').trim();
  final out = <SlideOutline>[];
  try {
    String? payload = extractSlidesJson(text);
    if (payload != null) {
      final decoded = jsonDecode(payload);
      final list = decoded is Map
          ? decoded['outline']
          : (decoded is List ? decoded : null);
      if (list is List) {
        for (final s in list.whereType<Map>()) {
          out.add(SlideOutline.fromMap(s));
        }
      }
    }
  } catch (_) {}
  return out;
}
