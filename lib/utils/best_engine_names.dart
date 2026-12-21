part of 'best_output_engine.dart';

String _cap(String s) {
  if (s.isEmpty) return s;
  return s[0].toUpperCase() + s.substring(1);
}

String _modelTail(String model) {
  var s = model.trim();
  if (s.isEmpty) return '';
  final slash = s.lastIndexOf('/');
  if (slash >= 0 && slash < s.length - 1) s = s.substring(slash + 1);
  return s;
}

/// Human-friendly model label, e.g. `gpt-4o` -> `GPT 4o`,
/// `gemini-2.5-pro` -> `Gemini 2.5 Pro`, `glm-4.6` -> `GLM 4.6`.
String prettifyModelName(String raw) {
  var s = _modelTail(raw);
  if (s.isEmpty) return '';
  s = s.replaceAll(
    RegExp(r':(free|beta|extended|nitro|floor|online|exacto)$',
        caseSensitive: false),
    '',
  );
  s = s.replaceAll(RegExp(r'-free$', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'-\d{4}-\d{2}-\d{2}$'), '');
  s = s.replaceAll(RegExp(r'-(preview|latest)$', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'\.(gguf|litertlm|bin)$', caseSensitive: false), '');
  final parts = s.split(RegExp(r'[-_\s]+'));
  final words = <String>[];
  for (final part in parts) {
    if (part.isEmpty) continue;
    final lower = part.toLowerCase();
    if (lower == 'gpt') {
      words.add('GPT');
      continue;
    }
    if (lower == 'glm') {
      words.add('GLM');
      continue;
    }
    if (const {'ai', 'vl', 'llm', 'api', 'tts', 'stt', 'ocr'}.contains(lower)) {
      words.add(lower.toUpperCase());
      continue;
    }
    if (RegExp(r'^\d').hasMatch(part)) {
      words.add(part);
      continue;
    }
    const brandCasings = <String, String>{
      'deepseek': 'DeepSeek',
      'chatgpt': 'ChatGPT',
      'minimax': 'MiniMax',
      'ernie': 'ERNIE',
    };
    final cased = brandCasings[lower];
    if (cased != null) {
      words.add(cased);
      continue;
    }
    words.add(_cap(part));
  }
  return words.join(' ');
}

const _brandPrefixes = <String, String>{
  'chatgpt': 'ChatGPT',
  'gpt': 'ChatGPT',
  'o1': 'O1',
  'o3': 'O3',
  'o4': 'O4',
  'gemini': 'Gemini',
  'gemma': 'Gemma',
  'claude': 'Claude',
  'deepseek': 'DeepSeek',
  'glm': 'GLM',
  'grok': 'Grok',
  'qwen': 'Qwen',
  'llama': 'Llama',
  'mistral': 'Mistral',
  'mixtral': 'Mistral',
  'codestral': 'Mistral',
  'kimi': 'Kimi',
  'moonshot': 'Kimi',
  'command': 'Cohere',
  'sonar': 'Perplexity',
  'phi': 'Phi',
  'nova': 'Nova',
  'ernie': 'ERNIE',
  'minimax': 'MiniMax',
};

const _providerBrands = <String, String>{
  'google': 'Gemini',
  'anthropic': 'Claude',
  'deepseek': 'DeepSeek',
  'xai': 'Grok',
  'zai': 'GLM',
  'mistral': 'Mistral',
};

bool _hasPrefix(String lower, String prefix) {
  if (!lower.startsWith(prefix)) return false;
  if (lower.length == prefix.length) return true;
  final next = lower[prefix.length];
  return RegExp(r'[\-_.\s0-9:]').hasMatch(next);
}

/// Friendly name a model is called inside the council, e.g.
/// `('openrouter', 'openai/gpt-4o')` -> `ChatGPT 4o`,
/// `('google', 'gemini-2.5-pro')` -> `Gemini 2.5 Pro`.
String councilBaseName(String provider, String model) {
  final tail = _modelTail(model);
  if (tail.isEmpty) return _cap(provider.trim());
  final lower = tail.toLowerCase();
  for (final entry in _brandPrefixes.entries) {
    if (!_hasPrefix(lower, entry.key)) continue;
    final rest = tail
        .substring(entry.key.length)
        .replaceAll(RegExp(r'^[\-_.\s:]+'), '');
    if (rest.isEmpty) return entry.value;
    final prettyRest = prettifyModelName(rest);
    if (prettyRest.isEmpty) return entry.value;
    return '${entry.value} $prettyRest';
  }
  final pBrand = _providerBrands[provider.trim().toLowerCase()];
  final pretty = prettifyModelName(tail);
  if (pBrand != null && pretty.isNotEmpty) {
    if (pretty.toLowerCase().startsWith(pBrand.toLowerCase())) return pretty;
    return '$pBrand $pretty';
  }
  return pretty.isEmpty ? tail : pretty;
}

/// Make duplicate council names unique by appending ` 2`, ` 3`, …
List<String> uniqueCouncilNames(List<String> bases) {
  final counts = <String, int>{};
  for (final b in bases) {
    final key = b.trim().toLowerCase();
    counts[key] = (counts[key] ?? 0) + 1;
  }
  final seen = <String, int>{};
  final out = <String>[];
  for (var i = 0; i < bases.length; i++) {
    var base = bases[i].trim();
    if (base.isEmpty) base = 'Model ${i + 1}';
    final key = base.toLowerCase();
    if ((counts[key] ?? 0) > 1) {
      final n = (seen[key] ?? 0) + 1;
      seen[key] = n;
      out.add(n == 1 ? base : '$base $n');
    } else {
      out.add(base);
    }
  }
  return out;
}

// ── Prompts ──

