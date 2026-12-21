/// Pure "Best Artificial Output" council engine — no GetX, no Flutter, no I/O.
///
/// Everything here is deterministic and unit-tested:
/// - friendly council names derived from provider/model ids
/// - prompt builders for each round (answers, peer review, debate, vote,
///   final synthesis)
/// - tolerant JSON parsers for peer reviews, debate replies and votes
/// - peer vote tallying (average peer score -> percentage)
library;

import 'dart:convert';

part 'best_engine_models.dart';
part 'best_engine_names.dart';
part 'best_engine_parse.dart';
part 'best_engine_prompts.dart';
part 'best_engine_tally.dart';

