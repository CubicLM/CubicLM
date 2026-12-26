part of '../../text_processing_toolkit_service.dart';

/// Character Frequency — tool implementation (char-frequency).

TptResult _advCharFrequency(Map<String, dynamic> v) {
  final text = _s(v, 'text');
  final includeWs = _b(v, 'includeWhitespace');
  final counts = <int, int>{};
  var total = 0;
  for (final cp in text.runes) {
    if (!includeWs && (cp == 0x20 || cp == 0x09 || cp == 0x0A || cp == 0x0D)) {
      continue;
    }
    counts[cp] = (counts[cp] ?? 0) + 1;
    total++;
  }
  if (total == 0) throw ArgumentError('Text contains no characters to count.');
  final entries = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  final maxCount = entries.first.value;
  final sb = StringBuffer();
  sb.writeln('CHARACTER FREQUENCY ($total characters, ${entries.length} distinct)');
  sb.writeln('─' * 56);
  for (final e in entries) {
    final ch = String.fromCharCode(e.key);
    final display = e.key == 0x20
        ? '(space)'
        : e.key == 0x0A
            ? '(newline)'
            : e.key == 0x09
                ? '(tab)'
                : ch;
    final pct = (e.value / total * 100).toStringAsFixed(1);
    final barLen = (e.value / maxCount * 40).round().clamp(0, 40);
    sb.writeln('${display.padRight(10)} ${e.value.toString().padLeft(5)}  (${pct.padLeft(5)}%)  ${'█' * barLen}');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '$total character${total == 1 ? '' : 's'} counted across ${entries.length} distinct character${entries.length == 1 ? '' : 's'}.',
    meta: {
      'total': total,
      'distinct': entries.length,
      if (entries.isNotEmpty) 'mostFrequent': String.fromCharCode(entries.first.key),
      if (entries.isNotEmpty) 'mostFrequentCount': entries.first.value,
    },
  );
}

// ── Ciphers ──────────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsCharFrequency() => [
        _mult('text', 'Text', def: 'hello world'),
        _bool('includeWhitespace', 'Include whitespace'),
      ];
