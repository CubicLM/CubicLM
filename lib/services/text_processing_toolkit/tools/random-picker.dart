part of '../../text_processing_toolkit_service.dart';

/// Random Picker — tool implementation (random-picker).

TptResult _advRandomPicker(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  var count = _i(v, 'count', 1).clamp(1, 100);
  final unique = _b(v, 'unique', true);
  final items = input
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  if (items.isEmpty) throw ArgumentError('Enter at least one item (one per line).');
  final rnd = math.Random();
  final picked = <String>[];
  if (unique) {
    final pool = [...items]..shuffle(rnd);
    picked.addAll(pool.take(math.min(count, pool.length)));
  } else {
    for (var i = 0; i < count; i++) {
      picked.add(items[rnd.nextInt(items.length)]);
    }
  }
  return TptResult(
    output: picked.join('\n'),
    detail: 'Picked ${picked.length} of ${items.length} item${items.length == 1 ? '' : 's'}${unique ? ' (unique)' : ''}.',
    meta: {'picked': picked.length, 'total': items.length, 'unique': unique},
  );
}

// ── Unicode inspector ────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsRandomPicker() => [
        _mult('input', 'Items (one per line)', def: 'alice\nbob\ncarol\ndan'),
        _num('count', 'Pick count', def: 1, min: 1, max: 100),
        _bool('unique', 'Unique picks', def: true),
      ];
