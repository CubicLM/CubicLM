part of '../../text_processing_toolkit_service.dart';

/// Symbol Tracker & Multiplier — tool implementation (symbol-tracker-multiplier).

TptResult _tptSymbolMultiplier(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final symbols = _s(v, 'symbols', '!?.');
  final times = _i(v, 'times', 3).clamp(1, 100);
  final rangeOn = _b(v, 'lineRangeEnabled');
  final start = math.max(1, _i(v, 'lineStart', 1));
  final endRaw = _i(v, 'lineEnd', 0);

  if (symbols.isEmpty) return const TptResult(output: '', detail: 'Enter one or more symbols.');
  if (input.length * times > 2000000) {
    throw ArgumentError(
        'That would produce too much output. Reduce the multiplier or shorten the text.');
  }
  final symbolSet = symbols.runes.toSet();
  final lines = input.split('\n');
  final end = endRaw <= 0 ? lines.length : math.min(lines.length, endRaw);
  final out = <String>[];
  var affected = 0;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final inRange = !rangeOn || (i + 1 >= start && i + 1 <= end);
    if (!inRange) {
      out.add(line);
      continue;
    }
    final sb = StringBuffer();
    for (final r in line.runes) {
      if (symbolSet.contains(r)) {
        sb.write(String.fromCharCode(r) * times);
        affected++;
      } else {
        sb.writeCharCode(r);
      }
    }
    out.add(sb.toString());
  }
  return TptResult(
    output: out.join('\n'),
    detail: 'Multiplied $affected symbol${affected == 1 ? '' : 's'} ×$times.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsSymbolTrackerMultiplier() => [
        _mult('input', 'Input',
            def: 'Hello!!! World??? Yes... (a+b)*c = \$9.99 #100% 🎉🎊'),
        _txt('symbols', 'Symbols to multiply', def: '!?.'),
        _num('times', 'Multiply by', def: 3, min: 1, max: 50),
        _bool('lineRangeEnabled', 'Limit to line range'),
        _num('lineStart', 'From line', def: 1, min: 1),
        _num('lineEnd', 'To line', def: 0, min: 0),
      ];
