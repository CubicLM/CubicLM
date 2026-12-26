part of '../../text_processing_toolkit_service.dart';

/// Password Generator — tool implementation (password-generator).

TptResult _tptPasswordGenerator(Map<String, dynamic> v) {
  final length = _i(v, 'length', 20).clamp(4, 256);
  final count = _i(v, 'count', 5).clamp(1, 100);
  final upper = _b(v, 'upper', true);
  final lower = _b(v, 'lower', true);
  final digits = _b(v, 'digits', true);
  final symbols = _b(v, 'symbols', true);
  final ambiguous = _b(v, 'ambiguous');
  const ambiguousChars = 'Il1O0o|`\'"';
  String filter(String s) => ambiguous ? s : s.split('').where((c) => !ambiguousChars.contains(c)).join();
  final upperSet = filter('ABCDEFGHIJKLMNOPQRSTUVWXYZ');
  final lowerSet = filter('abcdefghijklmnopqrstuvwxyz');
  final digitSet = filter('0123456789');
  final symbolSet = filter('!@#\$%^&*()-_=+[]{};:,.?/');
  final sets = <String>[
    if (upper) upperSet,
    if (lower) lowerSet,
    if (digits) digitSet,
    if (symbols) symbolSet,
  ];
  if (sets.isEmpty) throw ArgumentError('Select at least one character set.');
  final all = sets.join();
  final passwords = <String>[];
  for (var n = 0; n < count; n++) {
    final chars = <String>[];
    for (final set in sets) {
      if (set.isNotEmpty && chars.length < length) {
        chars.add(set[_secureRandom.nextInt(set.length)]);
      }
    }
    while (chars.length < length) {
      chars.add(all[_secureRandom.nextInt(all.length)]);
    }
    chars.shuffle(_secureRandom);
    passwords.add(chars.join());
  }
  final bits = (length * (math.log(all.length) / math.ln2)).round();
  return TptResult(
    output: passwords.join('\n'),
    detail: '$count password${count == 1 ? '' : 's'} of length $length generated (~$bits bits of entropy).',
    meta: {'count': count, 'length': length, 'entropyBits': bits},
  );
}

// ── SQL formatter ──────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsPasswordGenerator() => [
        _num('length', 'Length', def: 20, min: 4, max: 256),
        _num('count', 'How many', def: 5, min: 1, max: 100),
        _bool('upper', 'Uppercase A–Z', def: true),
        _bool('lower', 'Lowercase a–z', def: true),
        _bool('digits', 'Digits 0–9', def: true),
        _bool('symbols', 'Symbols', def: true),
        _bool('ambiguous', 'Allow ambiguous characters'),
      ];
