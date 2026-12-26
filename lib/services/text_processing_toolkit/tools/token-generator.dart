part of '../../text_processing_toolkit_service.dart';

/// Token Generator — tool implementation (token-generator).

TptResult _secToken(Map<String, dynamic> v) {
  final length = _i(v, 'length', 64).clamp(1, 4096);
  final upper = _b(v, 'upper', true);
  final lower = _b(v, 'lower', true);
  final digits = _b(v, 'digits', true);
  final symbols = _b(v, 'symbols');
  final custom = _s(v, 'custom').trim();
  final sets = <String>[
    if (upper) 'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
    if (lower) 'abcdefghijklmnopqrstuvwxyz',
    if (digits) '0123456789',
    if (symbols) '!@#\$%^&*()-_=+[]{};:,.<>?',
  ];
  var alphabet = custom.isNotEmpty ? custom : sets.join();
  if (alphabet.isEmpty) {
    throw ArgumentError('Select at least one character class or provide custom characters.');
  }
  // Deduplicate the alphabet.
  alphabet = alphabet.split('').toSet().join();
  final sb = StringBuffer();
  // Guarantee one character from each selected class when possible.
  final guaranteed = <String>[
    for (final set in (custom.isNotEmpty ? <String>[] : sets))
      set[_secureRandom.nextInt(set.length)],
  ];
  for (final ch in guaranteed) {
    if (sb.length < length) sb.write(ch);
  }
  while (sb.length < length) {
    sb.write(alphabet[_secureRandom.nextInt(alphabet.length)]);
  }
  var token = sb.toString().split('').toList()..shuffle(_secureRandom);
  token = token.take(length).toList();
  // (Shuffle above preserves guaranteed characters.)
  final out = token.join();
  return TptResult(
    output: out,
    detail: 'Generated a $length-character token.',
    meta: {'length': out.length},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsTokenGenerator() => [
        _num('length', 'Length', def: 64, min: 8, max: 512),
        _bool('upper', 'Uppercase', def: true),
        _bool('lower', 'Lowercase', def: true),
        _bool('digits', 'Digits', def: true),
        _bool('symbols', 'Symbols'),
        _txt('custom', 'Custom characters'),
      ];
