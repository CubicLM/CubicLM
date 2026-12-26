part of '../../text_processing_toolkit_service.dart';

/// Numeronym Generator — tool implementation (numeronym-generator).

TptResult _tptNumeronym(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final firstLast = _b(v, 'firstLast', true);
  final count = _i(v, 'count', 0).clamp(0, 99);
  final custom = _s(v, 'custom');
  final words = input.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return const TptResult(output: '', detail: 'Enter one or more words.');
  final out = <String>[];
  for (final raw in words) {
    final clean = raw.replaceAll(RegExp(r'^[^A-Za-z0-9]+|[^A-Za-z0-9]+$'), '');
    if (clean.isEmpty) {
      out.add(raw);
      continue;
    }
    final n = clean.length;
    final first = clean[0];
    final last = clean[n - 1];
    final middle = n > 2 ? clean.substring(1, n - 1) : '';
    final removed = n > 2 ? n - 2 : 0;
    if (custom.isNotEmpty) {
      out.add(custom
          .replaceAll('{w}', clean)
          .replaceAll('{f}', first)
          .replaceAll('{l}', last)
          .replaceAll('{m}', middle)
          .replaceAll('{n}', '$removed')
          .replaceAll('{c}', '$n'));
      continue;
    }
    if (n <= 2) {
      out.add(clean);
    } else if (firstLast) {
      final numShown = count > 0 ? math.min(count, 99) : removed;
      out.add('$first$numShown$last');
    } else {
      out.add('$first$middle$last');
    }
  }
  return TptResult(
    output: out.join(' '),
    detail: 'Generated ${out.length} numeronym${out.length == 1 ? '' : 's'}.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsNumeronymGenerator() => [
        _mult('input', 'Words',
            def: 'internationalization accessibility localization'),
        _bool('firstLast', 'Keep first and last letter', def: true),
        _num('count', 'Inner character count', def: 0, min: 0, max: 99),
        _txt('custom', 'Custom pattern',
            hint: 'Tokens: {w} {f} {l} {m} {n} {c}'),
      ];
