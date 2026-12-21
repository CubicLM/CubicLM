/// Slide deck schema, parser, and renderers (pure Dart, unit-tested).
///
/// The model is instructed to emit one fenced block:
/// ```slides
/// {"slides":[{"title":"...","points":["..."],"layout":"bullets",
///   "imagePrompt":"...","notes":"..."}]}
/// ```
///
/// Fallback: plain markdown split on `---` or `##` headings.
library slide_deck;

import 'dart:convert';

part 'slides/slide_export.dart';
part 'slides/slide_model.dart';
part 'slides/slide_parse.dart';
part 'slides/slide_prompts.dart';
part 'slides/slide_theme.dart';
