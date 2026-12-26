part of '../../text_processing_toolkit_service.dart';

/// Algebra Calculator — tool implementation (algebra-calc).

String _mathRender(_MathNode node) {
  if (node is _MathNum) return _mathFormat(node.value);
  if (node is _MathVar) return node.name;
  if (node is _MathUnary) {
    final child = _mathRender(node.child);
    return node.op == '-' ? '-($child)' : child;
  }
  if (node is _MathFunc) {
    return '${node.name}(${node.args.map(_mathRender).join(', ')})';
  }
  if (node is _MathBinary) {
    final l = _mathRender(node.left);
    final r = _mathRender(node.right);
    final prec = _mathPrec(node.op);
    String wrap(String s, _MathNode child, bool isRight) {
      if (child is _MathBinary) {
        final cp = _mathPrec(child.op);
        if (cp < prec || (isRight && cp == prec && (node.op == '-' || node.op == '/'))) {
          return '($s)';
        }
      }
      if (child is _MathUnary) return '($s)';
      return s;
    }
    return '${wrap(l, node.left, false)} ${node.op} ${wrap(r, node.right, true)}';
  }
  return '?';
}

int _mathPrec(String op) => switch (op) {
      '+' || '-' => 1,
      '*' || '/' || '%' => 2,
      '^' => 3,
      _ => 0,
    };

class _MathPoly {
  // exponent -> coefficient
  final Map<int, double> terms;
  _MathPoly([Map<int, double>? t]) : terms = _clean(t ?? {});
  static Map<int, double> _clean(Map<int, double> t) {
    final out = <int, double>{};
    t.forEach((e, c) {
      if (c.abs() > 1e-12) out[e] = c;
    });
    return out;
  }
  bool get isZero => terms.isEmpty;
  int get degree => terms.isEmpty ? -1 : terms.keys.reduce(math.max);
  double coeff(int e) => terms[e] ?? 0;

  _MathPoly add(_MathPoly o) {
    final out = {...terms};
    o.terms.forEach((e, c) => out[e] = (out[e] ?? 0) + c);
    return _MathPoly(out);
  }

  _MathPoly sub(_MathPoly o) {
    final out = {...terms};
    o.terms.forEach((e, c) => out[e] = (out[e] ?? 0) - c);
    return _MathPoly(out);
  }

  _MathPoly mul(_MathPoly o) {
    final out = <int, double>{};
    terms.forEach((e1, c1) {
      o.terms.forEach((e2, c2) {
        out[e1 + e2] = (out[e1 + e2] ?? 0) + c1 * c2;
      });
    });
    return _MathPoly(out);
  }

  _MathPoly powInt(int n) {
    if (n < 0) throw ArgumentError('Negative exponents are not polynomial.');
    var result = _MathPoly({0: 1});
    for (var i = 0; i < n; i++) {
      result = result.mul(this);
    }
    return result;
  }

  _MathPoly scale(double k) =>
      _MathPoly(terms.map((e, c) => MapEntry(e, c * k)));

  _MathPoly derivative() {
    final out = <int, double>{};
    terms.forEach((e, c) {
      if (e > 0) out[e - 1] = c * e;
    });
    return _MathPoly(out);
  }

  _MathPoly integral() {
    final out = <int, double>{};
    terms.forEach((e, c) {
      out[e + 1] = c / (e + 1);
    });
    return _MathPoly(out);
  }

  double evalAt(double x) {
    var sum = 0.0;
    terms.forEach((e, c) {
      sum += c * math.pow(x, e).toDouble();
    });
    return sum;
  }

  String render(String varName) {
    if (isZero) return '0';
    final exps = terms.keys.toList()..sort((a, b) => b.compareTo(a));
    final parts = <String>[];
    for (var i = 0; i < exps.length; i++) {
      final e = exps[i];
      final c = terms[e]!;
      final absC = c.abs();
      String term;
      if (e == 0) {
        term = _mathFormat(absC);
      } else {
        final varPart = e == 1 ? varName : '$varName^$e';
        term = absC == 1 ? varPart : '${_mathFormat(absC)}$varPart';
      }
      if (i == 0) {
        parts.add(c < 0 ? '-$term' : term);
      } else {
        parts.add(c < 0 ? '- $term' : '+ $term');
      }
    }
    return parts.join(' ');
  }
}

_MathPoly? _mathToPoly(_MathNode node, String varName) {
  if (node is _MathNum) return _MathPoly({0: node.value});
  if (node is _MathVar) {
    if (node.name.toLowerCase() == varName.toLowerCase()) {
      return _MathPoly({1: 1});
    }
    // Other variables are treated as unknown constants -> not polynomial.
    return null;
  }
  if (node is _MathUnary) {
    final child = _mathToPoly(node.child, varName);
    if (child == null) return null;
    return node.op == '-' ? child.scale(-1) : child;
  }
  if (node is _MathBinary) {
    final l = _mathToPoly(node.left, varName);
    final r = _mathToPoly(node.right, varName);
    if (l == null || r == null) return null;
    switch (node.op) {
      case '+':
        return l.add(r);
      case '-':
        return l.sub(r);
      case '*':
        return l.mul(r);
      case '/':
        if (r.isZero) throw ArgumentError('Division by zero polynomial.');
        if (r.degree == 0) return l.scale(1 / r.coeff(0));
        return null;
      case '^':
        if (r.degree != 0) return null;
        final e = r.coeff(0);
        if (e != e.roundToDouble() || e < 0 || e > 24) return null;
        return l.powInt(e.round());
      case '%':
        return null;
    }
  }
  return null;
}

_MathNode _mathDifferentiate(_MathNode node, String varName) {
  if (node is _MathNum) return _MathNum(0);
  if (node is _MathVar) {
    return _MathNum(node.name.toLowerCase() == varName.toLowerCase() ? 1 : 0);
  }
  if (node is _MathUnary) {
    return _MathUnary(node.op, _mathDifferentiate(node.child, varName));
  }
  if (node is _MathBinary) {
    final u = node.left, w = node.right;
    final du = _mathDifferentiate(u, varName);
    final dw = _mathDifferentiate(w, varName);
    switch (node.op) {
      case '+':
        return _MathBinary('+', du, dw);
      case '-':
        return _MathBinary('-', du, dw);
      case '*':
        return _MathBinary('+', _MathBinary('*', du, w), _MathBinary('*', u, dw));
      case '/':
        return _MathBinary(
          '/',
          _MathBinary('-', _MathBinary('*', du, w), _MathBinary('*', u, dw)),
          _MathBinary('^', w, _MathNum(2)),
        );
      case '^':
        // Constant exponent rule when exponent does not contain the variable.
        if (!_mathContainsVar(w, varName)) {
          return _MathBinary(
            '*',
            _MathBinary('*', w, _MathBinary('^', u, _MathBinary('-', w, _MathNum(1)))),
            du,
          );
        }
        return _MathBinary(
          '*',
          _MathBinary('^', u, w),
          _MathBinary(
            '+',
            _MathBinary('*', dw, _MathFunc('ln', [u])),
            _MathBinary('*', w, _MathBinary('/', du, u)),
          ),
        );
    }
  }
  if (node is _MathFunc) {
    final f = node.name;
    final u = node.args.first;
    final du = _mathDifferentiate(u, varName);
    switch (f) {
      case 'sin':
        return _MathBinary('*', _MathFunc('cos', [u]), du);
      case 'cos':
        return _MathUnary('-', _MathBinary('*', _MathFunc('sin', [u]), du));
      case 'tan':
        return _MathBinary('/', du, _MathBinary('^', _MathFunc('cos', [u]), _MathNum(2)));
      case 'exp':
        return _MathBinary('*', _MathFunc('exp', [u]), du);
      case 'ln':
      case 'log':
        return _MathBinary('/', du, u);
      case 'log10':
        return _MathBinary('/', du, _MathBinary('*', u, _MathNum(math.ln10)));
      case 'sqrt':
        return _MathBinary('/', du, _MathBinary('*', _MathNum(2), _MathFunc('sqrt', [u])));
      case 'asin':
        return _MathBinary('/', du, _MathFunc('sqrt', [_MathBinary('-', _MathNum(1), _MathBinary('^', u, _MathNum(2)))]));
      case 'acos':
        return _MathUnary('-', _MathBinary('/', du, _MathFunc('sqrt', [_MathBinary('-', _MathNum(1), _MathBinary('^', u, _MathNum(2)))])));
      case 'atan':
        return _MathBinary('/', du, _MathBinary('+', _MathNum(1), _MathBinary('^', u, _MathNum(2))));
      case 'sinh':
        return _MathBinary('*', _MathFunc('cosh', [u]), du);
      case 'cosh':
        return _MathBinary('*', _MathFunc('sinh', [u]), du);
      case 'tanh':
        return _MathBinary('/', du, _MathBinary('^', _MathFunc('cosh', [u]), _MathNum(2)));
    }
  }
  throw ArgumentError('Cannot differentiate this expression.');
}

bool _mathContainsVar(_MathNode node, String varName) {
  if (node is _MathVar) return node.name.toLowerCase() == varName.toLowerCase();
  if (node is _MathUnary) return _mathContainsVar(node.child, varName);
  if (node is _MathBinary) {
    return _mathContainsVar(node.left, varName) || _mathContainsVar(node.right, varName);
  }
  if (node is _MathFunc) {
    return node.args.any((a) => _mathContainsVar(a, varName));
  }
  return false;
}

_MathNode? _mathIntegrate(_MathNode node, String varName) {
  if (node is _MathNum) return _MathBinary('*', node, _MathVar(varName));
  if (node is _MathVar && node.name.toLowerCase() == varName.toLowerCase()) {
    return _MathBinary('/', _MathBinary('^', _MathVar(varName), _MathNum(2)), _MathNum(2));
  }
  if (node is _MathUnary && node.op == '-') {
    final inner = _mathIntegrate(node.child, varName);
    return inner == null ? null : _MathUnary('-', inner);
  }
  if (node is _MathBinary) {
    if (node.op == '+' || node.op == '-') {
      final l = _mathIntegrate(node.left, varName);
      final r = _mathIntegrate(node.right, varName);
      if (l == null || r == null) return null;
      return _MathBinary(node.op, l, r);
    }
    if (node.op == '*' || node.op == '/') {
      // Constant factor rule.
      if (!_mathContainsVar(node.left, varName)) {
        final inner = _mathIntegrate(node.right, varName);
        if (inner != null) {
          return node.op == '*'
              ? _MathBinary('*', node.left, inner)
              : _MathBinary('/', inner, node.left);
        }
      }
      if (!_mathContainsVar(node.right, varName) && node.op == '*') {
        final inner = _mathIntegrate(node.left, varName);
        if (inner != null) return _MathBinary('*', inner, node.right);
      }
      return null;
    }
    if (node.op == '^' && !_mathContainsVar(node.right, varName) &&
        node.left is _MathVar &&
        (node.left as _MathVar).name.toLowerCase() == varName.toLowerCase()) {
      final e = node.right is _MathNum ? (node.right as _MathNum).value : null;
      if (e != null && e != -1) {
        return _MathBinary(
          '/',
          _MathBinary('^', _MathVar(varName), _MathNum(e + 1)),
          _MathNum(e + 1),
        );
      }
    }
    return null;
  }
  if (node is _MathFunc) {
    final u = node.args.first;
    // ∫ sin(u) du etc. via substitution for linear u only (u = a·x + b).
    switch (node.name) {
      case 'sin':
        return _MathUnary('-', _MathFunc('cos', [u]));
      case 'cos':
        return _MathFunc('sin', [u]);
      case 'exp':
        return _MathFunc('exp', [u]);
      case 'ln':
      case 'log':
        return _MathBinary('-', _MathBinary('*', u, _MathFunc('ln', [u])), u);
    }
  }
  return null;
}

List<double> _mathRationalRoots(_MathPoly p) {
  // Use numeric root finding on a fine scan + bisection as a robust fallback,
  // and exact rational candidates for small integer polynomials.
  final roots = <double>[];
  final deg = p.degree;
  if (deg <= 0) return roots;
  final coeffs = [for (var e = deg; e >= 0; e--) p.coeff(e)];
  final isInt = coeffs.every((c) => (c - c.roundToDouble()).abs() < 1e-9);
  if (isInt) {
    final a0 = coeffs.last.round();
    final an = coeffs.first.round();
    if (a0 != 0 && an != 0) {
      List<int> divisors(int n) {
        final out = <int>[];
        final v = n.abs();
        for (var d = 1; d * d <= v; d++) {
          if (v % d == 0) {
            out.add(d);
            if (d * d != v) out.add(v ~/ d);
          }
        }
        return out;
      }
      for (final pv in divisors(a0)) {
        for (final qv in divisors(an)) {
          for (final sign in [1, -1]) {
            final r = sign * pv / qv;
            if ((p.evalAt(r)).abs() < 1e-6 && !roots.any((x) => (x - r).abs() < 1e-7)) {
              roots.add(r);
            }
          }
        }
      }
    }
  }
  // Numeric scan fallback.
  const lo = -20.0;
  const hi = 20.0;
  const steps = 4000;
  double? prevX;
  double? prevY;
  for (var i = 0; i <= steps; i++) {
    final x = lo + (hi - lo) * i / steps;
    final y = p.evalAt(x);
    if (prevX != null && prevY != null && prevY != 0 && ((prevY < 0 && y >= 0) || (prevY > 0 && y <= 0))) {
      var a = prevX, b = x, fa = prevY;
      for (var it = 0; it < 80; it++) {
        final mid = (a + b) / 2;
        final fm = p.evalAt(mid);
        if ((fa < 0 && fm <= 0) || (fa > 0 && fm >= 0)) {
          b = mid;
        } else {
          a = mid;
          fa = fm;
        }
      }
      final r = (a + b) / 2;
      if (!roots.any((v) => (v - r).abs() < 1e-5)) roots.add(r);
    }
    prevX = x;
    prevY = y;
  }
  roots.sort();
  return roots;
}

String _mathFactorPoly(_MathPoly p, String varName) {
  if (p.isZero) return '0';
  if (p.degree == 0) return _mathFormat(p.coeff(0));
  // Extract monomial factor x^k and content.
  var poly = p;
  var prefix = '';
  var k = 0;
  while (k <= poly.degree && poly.coeff(k) == 0) {
    k++;
  }
  if (k > 0) {
    prefix = varName == '' ? '' : (k == 1 ? varName : '$varName^$k');
    final shifted = <int, double>{};
    poly.terms.forEach((e, c) => shifted[e - k] = c);
    poly = _MathPoly(shifted);
    if (poly.degree == 0) {
      final c = poly.coeff(0);
      if (c == 1) return prefix;
      return '${_mathFormat(c)}$prefix';
    }
  }
  // Content (gcd-like via smallest non-zero coeff magnitude trimming).
  var content = 0.0;
  final coeffs = poly.terms.values.map((c) => c.abs()).toList();
  if (coeffs.isNotEmpty) {
    content = coeffs.reduce(math.min);
    // Only extract if all coeffs are (near-)multiples.
    final allMultiple = coeffs.every((c) => ((c / content) - (c / content).roundToDouble()).abs() < 1e-9);
    if (!allMultiple || content == 0) content = 1;
  }
  final primitives = content == 1 ? poly : poly.scale(1 / content);
  final factors = <String>[];
  var remaining = primitives;
  var guard = 0;
  while (remaining.degree >= 1 && guard++ < 12) {
    final roots = _mathRationalRoots(remaining);
    // Prefer near-integer / simple roots.
    double? chosen;
    for (final r in roots) {
      if ((r - r.roundToDouble()).abs() < 1e-6) {
        chosen = r;
        break;
      }
    }
    chosen ??= roots.isEmpty ? null : roots.first;
    if (chosen == null) break;
    // Synthetic division by (x - root).
    final deg = remaining.degree;
    final q = <int, double>{};
    var carry = 0.0;
    for (var e = deg; e >= 1; e--) {
      carry = remaining.coeff(e) + carry * chosen;
      if ((e - 1) >= 0) q[e - 1] = carry;
    }
    final remainder = remaining.coeff(0) + carry * chosen;
    if (remainder.abs() > 1e-6) break;
    final factorText = chosen == 0
        ? varName
        : chosen > 0
            ? '($varName - ${_mathFormat(chosen)})'
            : '($varName + ${_mathFormat(-chosen)})';
    factors.add(factorText);
    remaining = _MathPoly(q);
  }
  final parts = <String>[];
  if (prefix.isNotEmpty) parts.add(prefix);
  if (content != 1 && content != 0) parts.add(_mathFormat(content));
  parts.addAll(factors);
  if (remaining.degree >= 2) {
    parts.add('(${remaining.render(varName)})');
  } else if (remaining.degree == 1) {
    parts.add('(${remaining.render(varName)})');
  } else if (remaining.degree == 0 && remaining.coeff(0) != 1) {
    if (!(content != 1 || prefix.isNotEmpty || factors.isNotEmpty)) {
      parts.add(_mathFormat(remaining.coeff(0)));
    }
  }
  if (parts.isEmpty) return poly.render(varName);
  return parts.join('·');
}

List<double> _mathSolvePoly(_MathPoly p) {
  if (p.isZero) return [];
  final deg = p.degree;
  if (deg == 1) {
    return [ -p.coeff(0) / p.coeff(1) ];
  }
  if (deg == 2) {
    final a = p.coeff(2), b = p.coeff(1), c = p.coeff(0);
    final disc = b * b - 4 * a * c;
    if (disc < 0) return [];
    final s = math.sqrt(disc);
    final r1 = (-b - s) / (2 * a);
    final r2 = (-b + s) / (2 * a);
    if (disc == 0) return [r1];
    final out = [r1, r2]..sort();
    return out;
  }
  if (deg == 3) {
    final a = p.coeff(3), b = p.coeff(2), c = p.coeff(1), d = p.coeff(0);
    // Depress cubic t^3 + pt + q = 0 with x = t - b/(3a).
    final pn = (3 * a * c - b * b) / (3 * a * a);
    final qn = (2 * b * b * b - 9 * a * b * c + 27 * a * a * d) / (27 * a * a * a);
    final disc = (qn / 2) * (qn / 2) + (pn / 3) * (pn / 3) * (pn / 3);
    final shift = -b / (3 * a);
    double cbrt(double v) => v >= 0 ? math.pow(v, 1 / 3).toDouble() : -math.pow(-v, 1 / 3).toDouble();
    if (disc > 0) {
      final s = math.sqrt(disc);
      final t = cbrt(-qn / 2 + s) + cbrt(-qn / 2 - s);
      return [t + shift];
    }
    if (pn >= 0) return _mathRationalRoots(p);
    final m = 2 * math.sqrt(-pn / 3);
    final arg = (3 * qn / (pn * m)).clamp(-1, 1).toDouble();
    final theta = math.acos(arg) / 3;
    return [
      for (var k = 0; k < 3; k++) m * math.cos(theta - 2 * math.pi * k / 3) + shift,
    ]..sort();
  }
  return _mathRationalRoots(p);
}

TptResult _mathAlgebra(Map<String, dynamic> v) {
  final expr = _s(v, 'expression').trim();
  if (expr.isEmpty) throw ArgumentError('Enter an algebraic expression.');
  final varName = _s(v, 'variable', 'x').trim().isEmpty ? 'x' : _s(v, 'variable', 'x').trim();
  final operation = _s(v, 'operation', 'simplify');
  final ast = _MathParser(expr).parse();
  final poly = _mathToPoly(ast, varName);

  String polyText(_MathPoly p) => p.render(varName);

  switch (operation) {
    case 'expand':
      if (poly == null) {
        throw ArgumentError('Expansion is available for polynomial expressions (products/sums of powers of $varName).');
      }
      if (poly.degree < 0) {
        return const TptResult(output: '0', detail: 'Expanded expression is 0.', meta: {'result': '0'});
      }
      return TptResult(
        output: polyText(poly),
        detail: 'Expanded: $expr = ${polyText(poly)}.',
        meta: {'result': polyText(poly), 'operation': operation},
      );
    case 'factor':
      if (poly == null) {
        throw ArgumentError('Factoring is available for polynomial expressions in $varName.');
      }
      if (poly.isZero) {
        return const TptResult(output: '0', detail: '0 factors as 0.');
      }
      final factored = _mathFactorPoly(poly, varName);
      return TptResult(
        output: factored,
        detail: 'Factored $expr.',
        meta: {'result': factored, 'operation': operation},
      );
    case 'solve':
      if (poly == null) {
        throw ArgumentError('Solving is available for polynomial equations in $varName (degree ≤ 3 exact, higher numeric).');
      }
      if (poly.degree > 3) {
        final roots = _mathRationalRoots(poly);
        if (roots.isEmpty) {
          return TptResult(
            output: 'No (real/rational) roots found in the scanned range.',
            detail: 'No roots found for $expr = 0.',
            meta: {'roots': roots, 'operation': operation},
          );
        }
        return TptResult(
          output: roots.map((r) => '$varName = ${_mathFormat(r)}').join('\n'),
          detail: 'Solutions of $expr = 0.',
          meta: {'roots': roots, 'operation': operation},
        );
      }
      final roots = _mathSolvePoly(poly);
      if (roots.isEmpty) {
        return TptResult(
          output: 'No real solutions.',
          detail: '$expr = 0 has no real solutions.',
          meta: {'roots': roots, 'operation': operation},
        );
      }
      return TptResult(
        output: roots.map((r) => '$varName = ${_mathFormat(r)}').join('\n'),
        detail: 'Solutions of $expr = 0.',
        meta: {'roots': roots, 'operation': operation},
      );
    case 'differentiate':
      if (poly != null) {
        final d = poly.derivative();
        return TptResult(
          output: d.isZero ? '0' : polyText(d),
          detail: 'd/d$varName (${polyText(poly)}) = ${d.isZero ? '0' : polyText(d)}.',
          meta: {'result': d.isZero ? '0' : polyText(d), 'operation': operation},
        );
      }
      final dAst = _mathDifferentiate(ast, varName);
      final dPoly = _mathToPoly(dAst, varName);
      final text = dPoly != null ? (dPoly.isZero ? '0' : polyText(dPoly)) : _mathRender(dAst);
      return TptResult(
        output: text,
        detail: 'Derivative with respect to $varName.',
        meta: {'result': text, 'operation': operation},
      );
    case 'integrate':
      if (poly != null) {
        final integral = poly.integral();
        return TptResult(
          output: '${polyText(integral)} + C',
          detail: '∫(${polyText(poly)}) d$varName = ${polyText(integral)} + C.',
          meta: {'result': '${polyText(integral)} + C', 'operation': operation},
        );
      }
      final integralAst = _mathIntegrate(ast, varName);
      if (integralAst == null) {
        throw ArgumentError('This expression has no elementary antiderivative in the supported rules.');
      }
      final iPoly = _mathToPoly(integralAst, varName);
      final text = iPoly != null ? '${polyText(iPoly)} + C' : '${_mathRender(integralAst)} + C';
      return TptResult(
        output: text,
        detail: 'Antiderivative with respect to $varName (plus constant C).',
        meta: {'result': text, 'operation': operation},
      );
    case 'simplify':
    default:
      if (poly != null) {
        final text = poly.isZero ? '0' : polyText(poly);
        return TptResult(
          output: text,
          detail: 'Simplified: $expr = $text.',
          meta: {'result': text, 'operation': 'simplify'},
        );
      }
      // Constant-fold.
      try {
        final value = _mathEval(ast, const {});
        return TptResult(
          output: _mathFormat(value),
          detail: 'Simplified to a constant.',
          meta: {'result': _mathFormat(value), 'value': value},
        );
      } catch (_) {
        return TptResult(
          output: _mathRender(ast),
          detail: 'Expression rendered in canonical form.',
          meta: {'result': _mathRender(ast)},
        );
      }
  }
}

// ── Graph calculator data ────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsAlgebraCalc() => [
        _mult('expression', 'Expression', def: '2*(x+3) - x^2', rows: 3),
        _txt('variable', 'Variable', def: 'x'),
        _choice('operation', 'Operation',
            'simplify|expand|factor|solve|differentiate|integrate',
            def: 'simplify'),
      ];
