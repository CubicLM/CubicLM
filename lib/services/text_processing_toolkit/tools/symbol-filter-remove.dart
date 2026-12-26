part of '../../text_processing_toolkit_service.dart';

/// Symbol Filter & Bulk Remove — tool implementation (symbol-filter-remove).

TptResult _tptSymbolFilterRemove(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final symbols = _s(v, 'symbols', '#');
  final mode = _s(v, 'mode', 'keep');
  final matchAll = _b(v, 'matchAll');
  final emojiMode = _b(v, 'removeEmojiMode');
  final symSet = symbols.runes.toSet();
  bool isEmojiLine(String line) =>
      line.runes.any((r) => _isEmojiCodepoint(r));
  bool hasSym(String line) => line.runes.any(symSet.contains);
  bool hasSymbol(String line) =>
      emojiMode ? (isEmojiLine(line) || hasSym(line)) : hasSym(line);

  final lines = input.split('\n');
  final matching = mode == 'keep';
  final kept = <String>[];
  var removed = 0;
  for (final line in lines) {
    final chars = line.runes.map(String.fromCharCode).toList();
    bool hit;
    if (symbols.isEmpty) {
      hit = emojiMode ? isEmojiLine(line) : false;
    } else if (matchAll) {
      hit = chars.every((c) => symSet.contains(c.runes.first)) && chars.isNotEmpty;
    } else {
      hit = hasSymbol(line);
    }
    if (hit == matching) {
      kept.add(line);
    } else {
      removed++;
    }
  }
  return TptResult(
    output: kept.join('\n'),
    detail:
        'Kept ${kept.length} line${kept.length == 1 ? '' : 's'}, removed $removed.',
  );
}

// ── Unicode fancy formatter ────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsSymbolFilterRemove() => [
        _mult('input', 'Input',
            def: 'First #tag line\nPlain line\nAnother #tag and #two\nMore plain'),
        _txt('symbols', 'Symbols', def: '#'),
        _choice('mode', 'Line action', 'keep|remove'),
        _bool('matchAll', 'Line must contain every symbol'),
        _bool('removeEmojiMode', 'Also detect emoji lines'),
      ];
