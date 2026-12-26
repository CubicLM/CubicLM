part of '../../text_processing_toolkit_service.dart';

/// Graph Calculator — tool implementation (graph-calc).

TptResult _mathGraphCalc(Map<String, dynamic> v) {
  final exprRaw = _s(v, 'expression', 'x^2');
  final lines = exprRaw
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  if (lines.isEmpty) throw ArgumentError('Enter at least one function of x.');
  final xMin = _d(v, 'xMin', -10);
  final xMax = _d(v, 'xMax', 10);
  var yMin = _d(v, 'yMin', -10);
  var yMax = _d(v, 'yMax', 10);
  if (xMax <= xMin) throw ArgumentError('xMax must be greater than xMin.');
  if (yMax <= yMin) {
    yMin = -10;
    yMax = 10;
  }
  final showRoots = _b(v, 'showRoots');
  final showTable = _b(v, 'showTable');
  final series = <List<List<double>>>[];
  final fns = <_MathNode>[];
  final labels = <String>[];
  for (final line in lines) {
    var expr = line;
    final eqPos = expr.indexOf('=');
    if (eqPos > 0 && !expr.substring(0, eqPos).contains(RegExp(r'[+\-*/^(\d]'))) {
      expr = expr.substring(eqPos + 1).trim();
    }
    final ast = _MathParser(expr).parse();
    fns.add(ast);
    labels.add(expr);
    final pts = <List<double>>[];
    const n = 200;
    for (var i = 0; i <= n; i++) {
      final x = xMin + (xMax - xMin) * i / n;
      double y;
      try {
        y = _mathEval(ast, {'x': x});
      } catch (_) {
        continue;
      }
      if (y.isNaN || y.isInfinite) continue;
      pts.add([x, y]);
    }
    series.add(pts);
  }
  final roots = <double>[];
  if (showRoots) {
    for (final ast in fns) {
      double? prevX;
      double? prevY;
      const steps = 800;
      for (var i = 0; i <= steps; i++) {
        final x = xMin + (xMax - xMin) * i / steps;
        double y;
        try {
          y = _mathEval(ast, {'x': x});
        } catch (_) {
          prevX = null;
          continue;
        }
        if (prevX != null && prevY != null && prevY != 0 && y != 0 && ((prevY < 0 && y > 0) || (prevY > 0 && y < 0))) {
          var a = prevX, b = x, fa = prevY;
          for (var it = 0; it < 60; it++) {
            final mid = (a + b) / 2;
            double fm;
            try {
              fm = _mathEval(ast, {'x': mid});
            } catch (_) {
              break;
            }
            if ((fa < 0 && fm <= 0) || (fa > 0 && fm >= 0)) {
              b = mid;
            } else {
              a = mid;
              fa = fm;
            }
          }
          roots.add((a + b) / 2);
        }
        if (y == 0) roots.add(x);
        prevX = x;
        prevY = y;
      }
    }
  }
  final sb = StringBuffer();
  sb.writeln('GRAPH DATA');
  sb.writeln('─' * 56);
  sb.writeln('Functions: ${labels.join('  ·  ')}');
  sb.writeln('x range: ${_mathFormat(xMin)} … ${_mathFormat(xMax)}');
  sb.writeln('y range: ${_mathFormat(yMin)} … ${_mathFormat(yMax)}');
  sb.writeln('Sample points per function: ${series.isEmpty ? 0 : series.first.length}');
  if (roots.isNotEmpty) {
    sb.writeln('');
    sb.writeln('Roots (y = 0 crossings):');
    for (final r in roots) {
      sb.writeln('  x ≈ ${_mathFormat(r)}');
    }
  }
  if (showTable) {
    final tStart = _d(v, 'tableXStart', xMin);
    final tEnd = _d(v, 'tableXEnd', xMax);
    var tStep = _d(v, 'tableXStep', 1);
    if (tStep == 0) tStep = 1;
    sb.writeln('');
    sb.writeln('VALUE TABLE');
    sb.writeln('${'x'.padRight(12)}${labels.map((l) => l.padRight(16)).join()}');
    var x = tStart;
    var guard = 0;
    while ((tStep > 0 ? x <= tEnd + 1e-9 : x >= tEnd - 1e-9) && guard++ < 200) {
      final cells = <String>[];
      for (final ast in fns) {
        double y;
        try {
          y = _mathEval(ast, {'x': x});
          cells.add(_mathFormat(y).padRight(16));
        } catch (_) {
          cells.add('—'.padRight(16));
        }
      }
      sb.writeln('${_mathFormat(x).padRight(12)}${cells.join()}');
      x += tStep;
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Graph data for ${labels.join(', ')} ready.',
    preview: TptPreview(
      kind: 'graph',
      data: {
        'expressions': labels,
        'xMin': xMin,
        'xMax': xMax,
        'yMin': yMin,
        'yMax': yMax,
        'showGrid': _b(v, 'showGrid', true),
        'showAxes': _b(v, 'showAxes', true),
        'showNumbers': _b(v, 'showNumbers', true),
        'series': series,
        'roots': roots,
      },
    ),
    meta: {'expressions': labels, 'roots': roots},
  );
}

// ── Temperature ──────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsGraphCalc() => [
        _mult('expression', 'Function(s) of x',
            def: 'x^2', hint: 'One expression per line, optional y= prefix'),
        _num('xMin', 'X minimum', def: -10),
        _num('xMax', 'X maximum', def: 10),
        _num('yMin', 'Y minimum', def: -10),
        _num('yMax', 'Y maximum', def: 10),
        _bool('showGrid', 'Show grid', def: true),
        _bool('showAxes', 'Show axes', def: true),
        _bool('showNumbers', 'Show numbers', def: true),
        _bool('showRoots', 'Find roots'),
        _bool('showTable', 'Show value table'),
        _num('tableXStart', 'Table start', def: -10),
        _num('tableXEnd', 'Table end', def: 10),
        _num('tableXStep', 'Table step', def: 1, min: 0.01),
      ];
