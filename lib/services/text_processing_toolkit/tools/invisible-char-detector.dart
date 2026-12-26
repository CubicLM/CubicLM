part of '../../text_processing_toolkit_service.dart';

/// Invisible Character Detector — tool implementation (invisible-char-detector).

TptResult _advInvisible(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final includeNbsp = _b(v, 'removeNbsp', true);
  final runes = input.runes.toList();
  final counts = <int, int>{};
  final positions = <int, List<int>>{};
  for (var i = 0; i < runes.length; i++) {
    final cp = runes[i];
    if (_advIsInvisible(cp, includeNbsp)) {
      counts[cp] = (counts[cp] ?? 0) + 1;
      (positions[cp] ??= []).add(i);
    }
  }
  final total = counts.values.fold<int>(0, (a, b) => a + b);
  final cleaned = String.fromCharCodes(
    runes.where((cp) => !_advIsInvisible(cp, includeNbsp)),
  );
  final sb = StringBuffer();
  sb.writeln('INVISIBLE CHARACTER REPORT');
  sb.writeln('─' * 56);
  sb.writeln('Scanned ${runes.length} character${runes.length == 1 ? '' : 's'} — found $total invisible character${total == 1 ? '' : 's'}.');
  sb.writeln('');
  if (total == 0) {
    sb.writeln('No invisible characters found.');
  } else {
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final e in entries) {
      final cp = e.key;
      final name = cp == 0x00A0
          ? 'No-break space (NBSP)'
          : (_advInvisibleNames[cp] ?? 'Invisible / format character');
      final pos = positions[cp]!.take(12).join(', ');
      sb.writeln('U+${cp.toRadixString(16).toUpperCase().padLeft(4, '0')}  ${name.padRight(34)} ×${e.value}  at rune positions: $pos${positions[cp]!.length > 12 ? ', …' : ''}');
    }
  }
  sb.writeln('');
  sb.writeln('CLEANED TEXT (invisible characters removed):');
  sb.writeln('─' * 56);
  sb.writeln(cleaned.isEmpty ? '(empty)' : cleaned);
  return TptResult(
    output: sb.toString().trimRight(),
    detail: total == 0
        ? 'No invisible characters detected.'
        : 'Found $total invisible character${total == 1 ? '' : 's'} across ${counts.length} type${counts.length == 1 ? '' : 's'}; cleaned text provided.',
    meta: {
      'total': total,
      'types': counts.length,
      'cleaned': cleaned,
      for (final e in counts.entries) 'U+${e.key.toRadixString(16).toUpperCase()}': e.value,
    },
  );
}

// ── Unicode cleaner ──────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsInvisibleCharDetector() => [
        _mult('input', 'Input',
            def: 'Paste suspicious text\u200B here\u00A0to inspect it\uFEFF.'),
        _bool('removeNbsp', 'Treat NBSP as invisible', def: true),
      ];
