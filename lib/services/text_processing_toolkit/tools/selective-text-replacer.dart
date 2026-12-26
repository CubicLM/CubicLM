part of '../../text_processing_toolkit_service.dart';

/// Selective Text Replacer — tool implementation (selective-text-replacer).

TptResult _tptSelectiveTextReplacer(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final locks = _s(v, 'lockWords')
      .split(',')
      .map((e) => e.trim().toLowerCase())
      .where((e) => e.isNotEmpty)
      .toSet();
  final map = <String, String>{};
  for (final p in _tptReplacePairs(_s(v, 'replacements'))) {
    map[p.key.trim().toLowerCase()] = p.value.trim();
  }
  final tokens = RegExp(r"(\s+|[^\s]+)").allMatches(input).map((m) => m[0]!).toList();
  final out = StringBuffer();
  var replaced = 0, lockedCount = 0, unlocked = 0;
  for (final tok in tokens) {
    if (RegExp(r'^\s+$').hasMatch(tok)) {
      out.write(tok);
      continue;
    }
    final lower = tok.toLowerCase();
    if (locks.contains(lower)) {
      lockedCount++;
      out.write(tok);
      continue;
    }
    unlocked++;
    if (map.containsKey(lower)) {
      out.write(map[lower]!);
      replaced++;
    } else {
      out.write(tok);
    }
  }
  return TptResult(
    output: out.toString(),
    detail: 'Replaced $replaced word${replaced == 1 ? '' : 's'}; $lockedCount locked; $unlocked editable.',
  );
}

// ── Typography / font utilities ────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsSelectiveTextReplacer() => [
        _mult('input', 'Input',
            def: 'The quick brown fox jumps over the lazy dog'),
        _txt('lockWords', 'Locked words (comma separated)', def: 'fox, dog'),
        _mult('replacements', 'Changes for unlocked words (old => new)',
            def: 'quick => slow\nlazy => sleepy', rows: 3),
        _bool('keepSpaces', 'Keep original whitespace', def: true),
      ];
