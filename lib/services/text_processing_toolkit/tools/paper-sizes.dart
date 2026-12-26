part of '../../text_processing_toolkit_service.dart';

/// Paper Sizes — tool implementation (paper-sizes).

class _TptPaper {
  final String name;
  final double wMm, hMm;
  const _TptPaper(this.name, this.wMm, this.hMm);
  double get areaCm2 => wMm * hMm / 100;
}

const List<_TptPaper> _tptPaperList = [
  _TptPaper('A0', 841, 1189), _TptPaper('A1', 594, 841),
  _TptPaper('A2', 420, 594), _TptPaper('A3', 297, 420),
  _TptPaper('A4', 210, 297), _TptPaper('A5', 148, 210),
  _TptPaper('A6', 105, 148), _TptPaper('A7', 74, 105),
  _TptPaper('A8', 52, 74), _TptPaper('A9', 37, 52),
  _TptPaper('A10', 26, 37),
  _TptPaper('B0', 1000, 1414), _TptPaper('B1', 707, 1000),
  _TptPaper('B2', 500, 707), _TptPaper('B3', 353, 500),
  _TptPaper('B4', 250, 353), _TptPaper('B5', 176, 250),
  _TptPaper('B6', 125, 176),
  _TptPaper('C0', 917, 1297), _TptPaper('C1', 648, 917),
  _TptPaper('C2', 458, 648), _TptPaper('C3', 324, 458),
  _TptPaper('C4', 229, 324), _TptPaper('C5', 162, 229),
  _TptPaper('C6', 114, 162),
  _TptPaper('Letter', 215.9, 279.4), _TptPaper('Legal', 215.9, 355.6),
  _TptPaper('Ledger', 279.4, 431.8), _TptPaper('Tabloid', 279.4, 431.8),
  _TptPaper('Executive', 184.2, 266.7), _TptPaper('Statement', 139.7, 215.9),
  _TptPaper('Half Letter', 139.7, 215.9), _TptPaper('Folio', 210, 330),
  _TptPaper('Quarto', 215, 275), _TptPaper('Business Card', 88.9, 50.8),
  _TptPaper('Postcard', 101.6, 152.4), _TptPaper('Square', 210, 210),
  _TptPaper('JIS B5', 182, 257), _TptPaper('JIS B4', 257, 364),
  _TptPaper('Arch A', 228.6, 304.8), _TptPaper('Arch B', 304.8, 457.2),
];

TptResult _tptPaperSizes(Map<String, dynamic> v) {
  final search = _s(v, 'search').trim().toLowerCase();
  final unit = _s(v, 'unit', 'mm');
  final first = _s(v, 'first', 'A4').trim().toLowerCase();
  final second = _s(v, 'second', 'Letter').trim().toLowerCase();
  _TptPaper? find(String name) {
    for (final p in _tptPaperList) {
      if (p.name.toLowerCase() == name) return p;
    }
    return null;
  }

  String fmt(_TptPaper p) {
    if (unit == 'in') {
      final w = (p.wMm / 25.4).toStringAsFixed(2);
      final h = (p.hMm / 25.4).toStringAsFixed(2);
      return '${p.name.padRight(14)} $w × $h in   (${p.wMm.toStringAsFixed(1)} × ${p.hMm.toStringAsFixed(1)} mm)';
    }
    final w = (p.wMm / 25.4).toStringAsFixed(2);
    final h = (p.hMm / 25.4).toStringAsFixed(2);
    return '${p.name.padRight(14)} ${p.wMm.toStringAsFixed(1)} × ${p.hMm.toStringAsFixed(1)} mm   ($w × $h in)';
  }

  final filtered = _tptPaperList
      .where((p) => search.isEmpty || p.name.toLowerCase().contains(search))
      .toList();
  final sb = StringBuffer();
  sb.writeln('PAPER SIZES (${filtered.length})');
  for (final p in filtered) {
    sb.writeln(fmt(p));
  }
  final a = find(first), b = find(second);
  if (a != null && b != null) {
    sb.writeln('');
    sb.writeln('COMPARE: ${a.name} vs ${b.name}');
    sb.writeln('  Area: ${a.areaCm2.toStringAsFixed(1)} cm² vs ${b.areaCm2.toStringAsFixed(1)} cm² (ratio ${(a.areaCm2 / b.areaCm2).toStringAsFixed(2)}×)');
    sb.writeln('  Diagonal: ${_formatNum(math.sqrt(a.wMm * a.wMm + a.hMm * a.hMm) / 25.4, maxDecimals: 2)} in vs ${_formatNum(math.sqrt(b.wMm * b.wMm + b.hMm * b.hMm) / 25.4, maxDecimals: 2)} in');
    sb.writeln('  Fits ${a.name} on ${b.name}: ${a.wMm <= b.wMm && a.hMm <= b.hMm ? 'Yes' : 'No'}');
  } else if (first.isNotEmpty || second.isNotEmpty) {
    sb.writeln('');
    if (a == null && first.isNotEmpty) sb.writeln('Unknown paper: $first');
    if (b == null && second.isNotEmpty) sb.writeln('Unknown paper: $second');
  }
  return TptResult(output: sb.toString().trimRight(), detail: 'Paper sizes listed.');
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsPaperSizes() => [
        _txt('search', 'Search paper size'),
        _choice('unit', 'Unit', 'mm|in'),
        _txt('first', 'Compare first (name)', def: 'A4'),
        _txt('second', 'Compare second (name)', def: 'Letter'),
      ];
