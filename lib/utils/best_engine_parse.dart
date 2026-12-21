part of 'best_output_engine.dart';

String _asString(dynamic v) {
  if (v == null) return '';
  if (v is String) return v.trim();
  return v.toString().trim();
}

double? _asScore(dynamic v) {
  if (v is num) return v.toDouble().clamp(0.0, 10.0).toDouble();
  if (v is String) {
    final m = RegExp(r'-?\d+(?:\.\d+)?').firstMatch(v);
    if (m != null) {
      final d = double.tryParse(m.group(0)!);
      if (d != null) return d.clamp(0.0, 10.0).toDouble();
    }
  }
  return null;
}

String _normalizeStance(dynamic v) {
  final s = _asString(v).toLowerCase();
  if (s.contains('disagree') ||
      s.contains('incorrect') ||
      s.contains('against')) {
    return 'disagree';
  }
  if (s.contains('partial') ||
      s.contains('mixed') ||
      s.contains('somewhat') ||
      s.contains('partly')) {
    return 'partial';
  }
  if (s.contains('agree')) return 'agree';
  return '';
}

String _normalizeId(dynamic v) {
  var s = _asString(v);
  s = s.replaceAll(RegExp(r'^[\[\(\s]+|[\]\)\s]+$'), '');
  s = s.replaceAll(
    RegExp(r'^(model|id)\s*[:#\-]?\s*', caseSensitive: false),
    '',
  );
  return s.trim();
}

String _resolveId(dynamic raw, Map<String, String> idByAlias) {
  final normalized = _normalizeId(raw);
  if (normalized.isEmpty) return '';
  final lower = normalized.toLowerCase();
  final direct = idByAlias[lower];
  if (direct != null) return direct;
  final cleaned =
      lower.replaceAll(RegExp(r'''["`*']'''), '').trim();
  final direct2 = idByAlias[cleaned];
  if (direct2 != null) return direct2;
  for (final entry in idByAlias.entries) {
    if (entry.key.length >= 2 && cleaned.contains(entry.key)) {
      return entry.value;
    }
  }
  return '';
}

Map<String, dynamic> _stringKeyMap(Map raw) {
  final out = <String, dynamic>{};
  raw.forEach((k, v) => out[k.toString()] = v);
  return out;
}

int _matchingBracket(String s, int openIndex) {
  final stack = <String>[];
  var inString = false;
  var escaped = false;
  for (var i = openIndex; i < s.length; i++) {
    final ch = s[i];
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (ch == '\\') {
        escaped = true;
      } else if (ch == '"') {
        inString = false;
      }
      continue;
    }
    if (ch == '"') {
      inString = true;
    } else if (ch == '{') {
      stack.add('}');
    } else if (ch == '[') {
      stack.add(']');
    } else if (ch == '}' || ch == ']') {
      if (stack.isEmpty || stack.last != ch) return -1;
      stack.removeLast();
      if (stack.isEmpty) return i;
    }
  }
  return -1;
}

/// Extract the first decodable JSON object from a model reply.
///
/// Tolerates markdown fences, leading/trailing prose and trailing commas.
/// Fences inside JSON string values (e.g. a revised markdown answer) are
/// preserved.
Map<String, dynamic>? extractJsonObject(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return null;
  s = s.replaceFirst('\uFEFF', '');

  Map<String, dynamic>? tryDecode(String text) {
    var candidate = text.trim();
    if (candidate.isEmpty) return null;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final v = jsonDecode(candidate);
        if (v is Map) return _stringKeyMap(v);
        if (v is List) return _stringKeyMap({'ratings': v});
      } catch (_) {}
      // Retry once with trailing commas removed.
      candidate = candidate.replaceAllMapped(
        RegExp(r',\s*([}\]])'),
        (m) => m.group(1)!,
      );
    }
    return null;
  }

  final direct = tryDecode(s);
  if (direct != null) return direct;

  // Strip an outer markdown fence only when the whole reply is fenced.
  if (s.startsWith('```')) {
    final firstNl = s.indexOf('\n');
    if (firstNl > 0) {
      var inner = s.substring(firstNl + 1).trim();
      if (inner.endsWith('```')) {
        inner = inner.substring(0, inner.length - 3).trim();
      }
      final fenced = tryDecode(inner);
      if (fenced != null) return fenced;
    }
  }

  // Scan balanced JSON objects/arrays outside of strings, skipping stray
  // braces in prose like "use {x} safely".
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (ch != '{' && ch != '[') continue;
    final end = _matchingBracket(s, i);
    if (end <= i) continue;
    final map = tryDecode(s.substring(i, end + 1));
    if (map != null) return map;
  }
  return null;
}

List<Map<String, dynamic>> _ratingEntriesFrom(Map<String, dynamic> json) {
  final out = <Map<String, dynamic>>[];
  final raw = json['ratings'] ??
      json['scores'] ??
      json['reviews'] ??
      json['evaluations'] ??
      json['scorecard'];
  if (raw is List) {
    for (final item in raw) {
      if (item is Map) out.add(_stringKeyMap(item));
    }
    if (out.isNotEmpty) return out;
  }
  if (raw is Map) {
    raw.forEach((key, value) {
      final k = key.toString();
      if (value is Map) {
        final m = _stringKeyMap(value);
        m.putIfAbsent('model', () => k);
        out.add(m);
      } else if (value is num || value is String) {
        out.add({'model': k, 'score': value});
      }
    });
    if (out.isNotEmpty) return out;
  }
  // Top-level id -> object shape.
  for (final entry in json.entries) {
    if (entry.value is Map) {
      final m = _stringKeyMap(entry.value as Map);
      m.putIfAbsent('model', () => entry.key);
      out.add(m);
    }
  }
  return out;
}

double? _scoreFromItem(Map<String, dynamic> item) {
  for (final key in const [
    'score',
    'rating',
    'points',
    'mark',
    'value',
  ]) {
    if (item.containsKey(key)) {
      final s = _asScore(item[key]);
      if (s != null) return s;
    }
  }
  return null;
}

String _commentFromItem(Map<String, dynamic> item) {
  for (final key in const [
    'critique',
    'comment',
    'review',
    'feedback',
    'text',
    'reason',
    'notes',
    'explanation',
    'analysis',
  ]) {
    final v = item[key];
    if (v == null) continue;
    final s = _asString(v);
    if (s.isNotEmpty) return clipText(s, 1200);
  }
  return '';
}

/// Parse the peer-review round. Every returned draft targets a valid id and
/// has a score in 0..10. Unknown ids, self-ratings and duplicates are dropped.
List<CouncilRatingDraft> parseReviewRatings(
  String raw, {
  required Map<String, String> idByAlias,
  required Set<String> validIds,
}) {
  final out = <CouncilRatingDraft>[];
  final seen = <String>{};
  final json = extractJsonObject(raw);
  if (json != null) {
    for (final item in _ratingEntriesFrom(json)) {
      final rawId = item['model'] ??
          item['id'] ??
          item['target'] ??
          item['model_id'] ??
          item['modelId'] ??
          item['name'];
      final id = _resolveId(rawId, idByAlias);
      if (id.isEmpty || !validIds.contains(id) || !seen.add(id)) continue;
      final score = _scoreFromItem(item);
      if (score == null) continue;
      final stance = _normalizeStance(
        item['stance'] ??
            item['verdict'] ??
            item['agreement'] ??
            item['position'],
      );
      out.add(CouncilRatingDraft(
        targetId: id,
        score: score,
        stance: stance,
        comment: _commentFromItem(item),
      ));
    }
  }
  if (out.isEmpty && validIds.isNotEmpty) {
    // Regex salvage for slightly malformed JSON.
    final idPattern = validIds.map(RegExp.escape).join('|');
    final re = RegExp(
      '"?(?:model|id|target|model_id|modelId)"?\\s*:\\s*"?(?:\\[|\\()?($idPattern)(?:\\]|\\))?'
      '[\\s\\S]{0,240}?"?(?:score|rating|points)"?\\s*:\\s*"?(\\d+(?:\\.\\d+)?)',
      caseSensitive: false,
    );
    for (final m in re.allMatches(raw)) {
      final id = m.group(1)!;
      if (!validIds.contains(id) || !seen.add(id)) continue;
      final score =
          double.tryParse(m.group(2)!)?.clamp(0.0, 10.0).toDouble();
      if (score == null) continue;
      final end = (m.end + 320).clamp(0, raw.length);
      final segment = raw.substring(m.start, end);
      final cMatch = RegExp(
        r'"(?:critique|comment|review|feedback)"\s*:\s*"([^"]{0,1200})',
        caseSensitive: false,
      ).firstMatch(segment);
      out.add(CouncilRatingDraft(
        targetId: id,
        score: score,
        stance: '',
        comment: cMatch?.group(1)?.trim() ?? '',
      ));
    }
  }
  return out;
}

String _cleanRevisedAnswer(String raw, String currentAnswer) {
  var s = raw.trim();
  if (s.isEmpty) return '';
  final lower = s.toLowerCase();
  if (lower == 'null' ||
      lower == 'none' ||
      lower == 'n/a' ||
      lower == '""' ||
      lower == "''") {
    return '';
  }
  if (s.length < 180 &&
      RegExp(
        r'\b(no (changes|revision|revisions|edit|edits|update|updates) (needed|required)|same answer|unchanged|keep (the )?same|answer is (already )?(fine|correct|good))\b',
      ).hasMatch(lower)) {
    return '';
  }
  if (s.startsWith('```') && s.endsWith('```') && s.length > 6) {
    final firstNl = s.indexOf('\n');
    if (firstNl > 0) {
      s = s.substring(firstNl + 1, s.length - 3).trim();
    }
  }
  if (s.trim() == currentAnswer.trim()) return '';
  return clipText(s, 8000);
}

/// Parse the debate round: reply to critics + optional full revised answer.
CouncilDiscussionDraft? parseDiscussion(
  String raw, {
  String currentAnswer = '',
}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final json = extractJsonObject(trimmed);
  if (json == null) {
    return CouncilDiscussionDraft(
      reply: clipText(trimmed, 3000),
      revisedAnswer: '',
    );
  }
  String pick(List<String> keys) {
    for (final k in keys) {
      final v = json[k];
      if (v == null) continue;
      final s = _asString(v);
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  final reply = clipText(
    pick([
      'reply',
      'response',
      'defense',
      'argument',
      'message',
      'answer_to_critics',
      'critique_response',
    ]),
    3000,
  );
  final revised = _cleanRevisedAnswer(
    pick([
      'revised_answer',
      'revisedAnswer',
      'revised',
      'new_answer',
      'newAnswer',
      'improved_answer',
      'final_answer',
      'answer',
    ]),
    currentAnswer,
  );
  if (reply.isEmpty && revised.isEmpty) return null;
  return CouncilDiscussionDraft(reply: reply, revisedAnswer: revised);
}

/// Parse the final-vote round: peer scores, best model id and reason.
CouncilVoteDraft? parseVote(
  String raw, {
  required Map<String, String> idByAlias,
  required Set<String> validIds,
}) {
  final json = extractJsonObject(raw);
  if (json == null) return null;
  final ratings = parseReviewRatings(
    raw,
    idByAlias: idByAlias,
    validIds: validIds,
  )
      .map((d) => CouncilRatingDraft(
            targetId: d.targetId,
            score: d.score,
            comment: d.comment,
          ))
      .toList();
  final bestRaw = json['best'] ??
      json['best_model'] ??
      json['bestModel'] ??
      json['winner'] ??
      json['top'] ??
      json['choice'] ??
      json['pick'];
  final best = _resolveId(bestRaw, idByAlias);
  final reason = clipText(
    _asString(
      json['reason'] ??
          json['summary'] ??
          json['explanation'] ??
          json['why'] ??
          '',
    ),
    600,
  );
  if (ratings.isEmpty && best.isEmpty) return null;
  return CouncilVoteDraft(
    ratings: ratings.where((r) => validIds.contains(r.targetId)).toList(),
    bestId: validIds.contains(best) ? best : '',
    reason: reason,
  );
}

// ── Tallying ──

