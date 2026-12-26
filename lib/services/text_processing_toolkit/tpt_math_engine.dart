part of '../text_processing_toolkit_service.dart';

/// Math & measurement tools: expression evaluation, percentage/ETA
/// calculators, a small symbolic algebra engine, graph data generation,
/// temperature/time/unit conversions.
TptResult? _runTptMathTool(String slug, Map<String, dynamic> v) {
  switch (slug) {
    case 'math-evaluator':
      return _mathEvaluator(v);
    case 'percentage-calc':
      return _mathPercentage(v);
    case 'eta-calculator':
      return _mathEta(v);
    case 'algebra-calc':
      return _mathAlgebra(v);
    case 'sci-calc':
      return _mathSciCalc(v);
    case 'graph-calc':
      return _mathGraphCalc(v);
    case 'temp-converter':
      return _mathTempConverter(v);
    case 'time-calc':
      return _mathTimeCalc(v);
    case 'unit-converter':
      return _mathUnitConverter(v);
  }
  return null;
}

// ── Expression AST & parser ──────────────────────────────────────────────

abstract class _MathNode {}

class _MathNum extends _MathNode {
  final double value;
  _MathNum(this.value);
}

class _MathVar extends _MathNode {
  final String name;
  _MathVar(this.name);
}

class _MathUnary extends _MathNode {
  final String op;
  final _MathNode child;
  _MathUnary(this.op, this.child);
}

class _MathFunc extends _MathNode {
  final String name;
  final List<_MathNode> args;
  _MathFunc(this.name, this.args);
}

class _MathBinary extends _MathNode {
  final String op;
  final _MathNode left;
  final _MathNode right;
  _MathBinary(this.op, this.left, this.right);
}

class _MathParser {
  final String src;
  int pos = 0;
  _MathParser(this.src);

  bool get _eof => pos >= src.length;
  String get _ch => _eof ? '' : src[pos];

  void _skip() {
    while (!_eof && (src[pos] == ' ' || src[pos] == '\t')) {
      pos++;
    }
  }

  _MathNode parse() {
    final node = _parseAddSub();
    _skip();
    if (!_eof) throw ArgumentError('Unexpected character "$_ch" at position ${pos + 1}.');
    return node;
  }

  _MathNode _parseAddSub() {
    var node = _parseMulDiv();
    while (true) {
      _skip();
      if (_ch == '+') {
        pos++;
        node = _MathBinary('+', node, _parseMulDiv());
      } else if (_ch == '-') {
        pos++;
        node = _MathBinary('-', node, _parseMulDiv());
      } else {
        return node;
      }
    }
  }

  _MathNode _parseMulDiv() {
    var node = _parsePower();
    while (true) {
      _skip();
      if (_ch == '*') {
        // Guard against '**' handled in power (already consumed); single *.
        pos++;
        node = _MathBinary('*', node, _parsePower());
      } else if (_ch == '/') {
        if (pos + 1 < src.length && src[pos + 1] == '/') break;
        pos++;
        node = _MathBinary('/', node, _parsePower());
      } else if (_ch == '%') {
        // Percent as modulo when between operands; postfix handled below.
        pos++;
        node = _MathBinary('%', node, _parsePower());
      } else if (_startsPrimary()) {
        // Implicit multiplication: 2x, 2(x+1), (x)(y), 3pi.
        node = _MathBinary('*', node, _parsePower());
      } else {
        return node;
      }
    }
    return node;
  }

  bool _startsPrimary() {
    _skip();
    if (_eof) return false;
    final c = _ch;
    return RegExp(r'[0-9A-Za-z_(]').hasMatch(c);
  }

  _MathNode _parsePower() {
    var node = _parseUnary();
    _skip();
    if (_ch == '^' || src.startsWith('**', pos)) {
      pos += _ch == '^' ? 1 : 2;
      final exponent = _parsePower();
      node = _MathBinary('^', node, exponent);
    }
    return node;
  }

  _MathNode _parseUnary() {
    _skip();
    if (_ch == '-') {
      pos++;
      return _MathUnary('-', _parseUnary());
    }
    if (_ch == '+') {
      pos++;
      return _parseUnary();
    }
    var node = _parsePrimary();
    // Postfix factorial and percent.
    while (true) {
      _skip();
      if (_ch == '!') {
        pos++;
        node = _MathFunc('factorial', [node]);
      } else if (_ch == '%' && (_eof || pos + 1 >= src.length || !RegExp(r'[0-9A-Za-z_(]').hasMatch(src[pos + 1]))) {
        pos++;
        node = _MathBinary('/', node, _MathNum(100));
      } else {
        break;
      }
    }
    return node;
  }

  _MathNode _parsePrimary() {
    _skip();
    if (_eof) throw ArgumentError('Unexpected end of expression.');
    final c = _ch;
    if (c == '(') {
      pos++;
      final inside = _parseAddSub();
      _skip();
      if (_ch != ')') throw ArgumentError('Missing closing parenthesis.');
      pos++;
      return inside;
    }
    if (RegExp(r'[0-9.]').hasMatch(c)) {
      final start = pos;
      var seenDot = false;
      while (!_eof && RegExp(r'[0-9.]').hasMatch(_ch)) {
        if (_ch == '.') {
          if (seenDot) break;
          seenDot = true;
        }
        pos++;
      }
      // Scientific notation.
      if (!_eof && (_ch == 'e' || _ch == 'E')) {
        var probe = pos + 1;
        if (probe < src.length && (src[probe] == '+' || src[probe] == '-')) probe++;
        if (probe < src.length && RegExp(r'[0-9]').hasMatch(src[probe])) {
          pos = probe;
          while (!_eof && RegExp(r'[0-9]').hasMatch(_ch)) {
            pos++;
          }
        } else if (src[pos] == 'e' && probe < src.length && RegExp(r'[A-Za-z]').hasMatch(src[probe])) {
          // Number followed by constant e as separate factor (implicit mul).
        }
      }
      final text = src.substring(start, pos);
      final value = double.tryParse(text);
      if (value == null) throw ArgumentError('Invalid number "$text".');
      return _MathNum(value);
    }
    if (RegExp(r'[A-Za-z_]').hasMatch(c)) {
      final start = pos;
      while (!_eof && RegExp(r'[A-Za-z0-9_]').hasMatch(_ch)) {
        pos++;
      }
      final name = src.substring(start, pos);
      final lower = name.toLowerCase();
      _skip();
      if (_ch == '(') {
        pos++;
        final args = <_MathNode>[];
        _skip();
        if (_ch != ')') {
          args.add(_parseAddSub());
          while (true) {
            _skip();
            if (_ch == ',') {
              pos++;
              args.add(_parseAddSub());
            } else {
              break;
            }
          }
        }
        _skip();
        if (_ch != ')') throw ArgumentError('Missing closing parenthesis for "$name".');
        pos++;
        return _MathFunc(lower, args);
      }
      const constants = {
        'pi': math.pi,
        'π': math.pi,
        'tau': 2 * math.pi,
        'e': math.e,
        'phi': 1.618033988749895,
        'golden': 1.618033988749895,
      };
      if (constants.containsKey(lower)) return _MathNum(constants[lower]!);
      return _MathVar(name);
    }
    throw ArgumentError('Unexpected character "$c" at position ${pos + 1}.');
  }
}

double _mathConvertAngle(double v, bool deg) => deg ? v * math.pi / 180 : v;
double _mathFromAngle(double v, bool deg) => deg ? v * 180 / math.pi : v;

double _mathEval(_MathNode node, Map<String, double> vars, {bool deg = false}) {
  if (node is _MathNum) return node.value;
  if (node is _MathVar) {
    final v = vars[node.name.toLowerCase()] ?? vars[node.name];
    if (v == null) throw ArgumentError('Unknown variable "${node.name}".');
    return v;
  }
  if (node is _MathUnary) {
    final v = _mathEval(node.child, vars, deg: deg);
    return node.op == '-' ? -v : v;
  }
  if (node is _MathBinary) {
    final l = _mathEval(node.left, vars, deg: deg);
    final r = _mathEval(node.right, vars, deg: deg);
    switch (node.op) {
      case '+':
        return l + r;
      case '-':
        return l - r;
      case '*':
        return l * r;
      case '/':
        if (r == 0) throw ArgumentError('Division by zero.');
        return l / r;
      case '%':
        return l % r;
      case '^':
        return math.pow(l, r).toDouble();
    }
    throw ArgumentError('Unknown operator ${node.op}');
  }
  if (node is _MathFunc) {
    final name = node.name;
    double arg(int i) => _mathEval(node.args[i], vars, deg: deg);
    switch (name) {
      case 'sin':
        return math.sin(_mathConvertAngle(arg(0), deg));
      case 'cos':
        return math.cos(_mathConvertAngle(arg(0), deg));
      case 'tan':
        return math.tan(_mathConvertAngle(arg(0), deg));
      case 'asin':
      case 'arcsin':
        return _mathFromAngle(math.asin(arg(0).clamp(-1, 1).toDouble()), deg);
      case 'acos':
      case 'arccos':
        return _mathFromAngle(math.acos(arg(0).clamp(-1, 1).toDouble()), deg);
      case 'atan':
      case 'arctan':
        return _mathFromAngle(math.atan(arg(0)), deg);
      case 'atan2':
        return _mathFromAngle(math.atan2(arg(0), arg(1)), deg);
      case 'sinh':
        return (math.exp(arg(0)) - math.exp(-arg(0))) / 2;
      case 'cosh':
        return (math.exp(arg(0)) + math.exp(-arg(0))) / 2;
      case 'tanh':
        final e2x = math.exp(2 * arg(0)); return (e2x - 1) / (e2x + 1);
      case 'asinh':
        return math.log(arg(0) + math.sqrt(arg(0) * arg(0) + 1));
      case 'acosh':
        return math.log(arg(0) + math.sqrt(arg(0) * arg(0) - 1));
      case 'atanh':
        return 0.5 * math.log((1 + arg(0)) / (1 - arg(0)));
      case 'exp':
        return math.exp(arg(0));
      case 'ln':
      case 'log':
        final v = arg(0);
        if (v <= 0) throw ArgumentError('log of a non-positive number.');
        return name == 'log' && node.args.length > 1
            ? math.log(v) / math.log(arg(1))
            : math.log(v);
      case 'log10':
        return math.log(arg(0)) / math.ln10;
      case 'log2':
        return math.log(arg(0)) / math.log(2);
      case 'sqrt':
        final v = arg(0);
        if (v < 0) throw ArgumentError('Square root of a negative number.');
        return math.sqrt(v);
      case 'cbrt':
        return math.pow(arg(0).abs(), 1 / 3).toDouble() * (arg(0) < 0 ? -1 : 1);
      case 'abs':
        return arg(0).abs();
      case 'floor':
        return arg(0).floorToDouble();
      case 'ceil':
      case 'ceiling':
        return arg(0).ceilToDouble();
      case 'round':
        return arg(0).roundToDouble();
      case 'factorial':
        final v = arg(0);
        if (v < 0 || v != v.roundToDouble()) {
          // Gamma extension for non-integers (excluding negative integers).
          return _mathGamma(v + 1);
        }
        var result = 1.0;
        for (var i = 2; i <= v.round(); i++) {
          result *= i;
          if (result.isInfinite) break;
        }
        return result;
      case 'min':
        return node.args.map((a) => _mathEval(a, vars, deg: deg)).reduce(math.min);
      case 'max':
        return node.args.map((a) => _mathEval(a, vars, deg: deg)).reduce(math.max);
      case 'pow':
        return math.pow(arg(0), arg(1)).toDouble();
      case 'hypot':
        return math.sqrt(arg(0) * arg(0) + arg(1) * arg(1));
      case 'deg':
        return arg(0) * 180 / math.pi;
      case 'rad':
        return arg(0) * math.pi / 180;
      default:
        throw ArgumentError('Unknown function "$name".');
    }
  }
  throw ArgumentError('Invalid expression.');
}

double _mathGamma(double x) {
  // Lanczos approximation.
  const p = [
    0.99999999999980993, 676.5203681218851, -1259.1392167224028,
    771.32342877765313, -176.61502916214059, 12.507343278686905,
    -0.13857109526572012, 9.9843695780195716e-6, 1.5056327351493116e-7,
  ];
  if (x < 0.5) {
    return math.pi / (math.sin(math.pi * x) * _mathGamma(1 - x));
  }
  x -= 1;
  var a = p[0];
  for (var i = 1; i < p.length; i++) {
    a += p[i] / (x + i);
  }
  final t = x + 7.5;
  return math.sqrt(2 * math.pi) * math.pow(t, x + 0.5).toDouble() * math.exp(-t) * a;
}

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

String _mathFormat(double v) {
  if (v.isNaN) return 'NaN';
  if (v.isInfinite) return v > 0 ? 'Infinity' : '-Infinity';
  if (v == v.roundToDouble() && v.abs() < 1e15) return v.round().toString();
  var s = v.toStringAsFixed(10);
  s = s.replaceFirst(RegExp(r'0+$'), '');
  if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  return s;
}

TptResult _mathEvaluator(Map<String, dynamic> v) {
  final input = _s(v, 'input').trim();
  if (input.isEmpty) throw ArgumentError('Enter an expression to evaluate.');
  final deg = _s(v, 'angleMode', 'rad') == 'deg';
  final showSteps = _b(v, 'showSteps', true);
  final ast = _MathParser(input).parse();
  // Unknown variables (other than constants) produce a friendly error.
  final value = _mathEval(ast, const {}, deg: deg);
  final sb = StringBuffer();
  sb.writeln(input);
  sb.writeln('= ${_mathFormat(value)}');
  if (showSteps) {
    sb.writeln('');
    sb.writeln('Parsed expression: ${_mathRender(ast)}');
    sb.writeln('Angle mode: ${deg ? 'degrees' : 'radians'}');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '$input = ${_mathFormat(value)}.',
    meta: {'value': value, 'expression': input, 'angleMode': deg ? 'deg' : 'rad'},
  );
}

TptResult _mathSciCalc(Map<String, dynamic> v) {
  final input = (_s(v, 'expression').isNotEmpty
          ? _s(v, 'expression')
          : (_s(v, 'input').isNotEmpty ? _s(v, 'input') : _s(v, 'text')))
      .trim();
  if (input.isEmpty) {
    return const TptResult(
      output: 'Scientific calculator — type an expression such as sin(pi/4)^2 + log10(1000).',
      detail: 'No expression supplied.',
    );
  }
  final deg = _s(v, 'angleMode', 'rad') == 'deg';
  final ast = _MathParser(input).parse();
  final value = _mathEval(ast, const {}, deg: deg);
  return TptResult(
    output: '$input\n= ${_mathFormat(value)}',
    detail: '$input = ${_mathFormat(value)}.',
    meta: {'value': value, 'expression': input},
  );
}

// ── Percentage calculator ────────────────────────────────────────────────

double _mathParseNum(String raw, String label) {
  final cleaned = raw.trim().replaceAll('%', '').replaceAll(',', '');
  final value = double.tryParse(cleaned);
  if (value == null) throw ArgumentError('“$label” must be a number (got "$raw").');
  return value;
}

TptResult _mathPercentage(Map<String, dynamic> v) {
  final x = _mathParseNum(_s(v, 'x', '200'), 'X');
  final p = _mathParseNum(_s(v, 'p', '15'), 'P');
  final nx = _mathParseNum(_s(v, 'nX', '25'), 'Part value');
  final ny = _mathParseNum(_s(v, 'nY', '200'), 'Whole value');
  final from = _mathParseNum(_s(v, 'from', '100'), 'From value');
  final to = _mathParseNum(_s(v, 'to', '120'), 'To value');
  final part = x * p / 100;
  final whole = p == 0 ? double.nan : x * 100 / p;
  final ratioPct = ny == 0 ? double.nan : nx / ny * 100;
  final diff = to - from;
  final diffPct = from == 0 ? double.nan : diff / from * 100;
  final sb = StringBuffer();
  sb.writeln('PERCENTAGE CALCULATOR');
  sb.writeln('─' * 56);
  sb.writeln('$p% of $x = ${_mathFormat(part)}');
  sb.writeln('$x is $p% of ${_mathFormat(whole)}');
  sb.writeln('$nx is ${_mathFormat(ratioPct)}% of $ny');
  sb.writeln('Change from $from to $to: ${_mathFormat(diff)} (${_mathFormat(diffPct)}%)');
  sb.writeln('Increase $x by $p%: ${_mathFormat(x + part)}');
  sb.writeln('Decrease $x by $p%: ${_mathFormat(x - part)}');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '$p% of $x = ${_mathFormat(part)}; $nx is ${_mathFormat(ratioPct)}% of $ny.',
    meta: {'part': part, 'whole': whole, 'ratioPct': ratioPct, 'changePct': diffPct},
  );
}

// ── ETA calculator ───────────────────────────────────────────────────────

String _mathFormatDuration(double seconds) {
  if (!seconds.isFinite) return 'Unknown';
  var total = seconds.round();
  if (total < 0) total = 0;
  final days = total ~/ 86400;
  final hours = (total % 86400) ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final secs = total % 60;
  final parts = <String>[];
  if (days > 0) parts.add('${days}d');
  if (hours > 0) parts.add('${hours}h');
  if (minutes > 0) parts.add('${minutes}m');
  if (secs > 0 || parts.isEmpty) parts.add('${secs}s');
  return parts.join(' ');
}

TptResult _mathEta(Map<String, dynamic> v) {
  final total = _d(v, 'unitCount', 186);
  final perSpan = _d(v, 'unitPerTimeSpan', 3);
  final spanLen = _d(v, 'timeSpan', 5);
  final spanUnit = _s(v, 'timeSpanUnit', 'min');
  if (total < 0 || perSpan <= 0 || spanLen <= 0) {
    throw ArgumentError('Total units, units per span and span length must be positive.');
  }
  final unitSeconds = switch (spanUnit) {
    'ms' => 0.001,
    's' => 1.0,
    'h' => 3600.0,
    _ => 60.0,
  };
  final spanSeconds = spanLen * unitSeconds;
  final ratePerSecond = perSpan / spanSeconds;
  final etaSeconds = total / ratePerSecond;
  final perUnitSeconds = 1 / ratePerSecond;
  final finish = DateTime.now().add(Duration(milliseconds: (etaSeconds * 1000).round()));
  final sb = StringBuffer();
  sb.writeln('ETA CALCULATOR');
  sb.writeln('─' * 56);
  sb.writeln('Total units:       ${_mathFormat(total)}');
  sb.writeln('Rate:              ${_mathFormat(perSpan)} units per ${_mathFormat(spanLen)} $spanUnit');
  sb.writeln('Time per unit:     ${_mathFormat(perUnitSeconds)}s');
  sb.writeln('Estimated total:   ${_mathFormatDuration(etaSeconds)}');
  sb.writeln('Finish (from now): ${finish.toString().substring(0, 19)}');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${_mathFormat(total)} units at ${_mathFormat(ratePerSecond)}/s take about ${_mathFormatDuration(etaSeconds)}.',
    meta: {'etaSeconds': etaSeconds, 'perUnitSeconds': perUnitSeconds, 'ratePerSecond': ratePerSecond},
  );
}

// ── Symbolic algebra (polynomial core) ───────────────────────────────────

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

TptResult _mathTempConverter(Map<String, dynamic> v) {
  final value = _mathParseNum(_s(v, 'input', '300'), 'Temperature');
  final from = _s(v, 'fromUnit', 'kelvin').toLowerCase();
  final double celsius;
  switch (from) {
    case 'celsius':
    case 'c':
    case '°c':
      celsius = value;
      break;
    case 'fahrenheit':
    case 'f':
    case '°f':
      celsius = (value - 32) * 5 / 9;
      break;
    case 'kelvin':
    case 'k':
    default:
      celsius = value - 273.15;
  }
  final kelvin = celsius + 273.15;
  final fahrenheit = celsius * 9 / 5 + 32;
  final sb = StringBuffer();
  sb.writeln('TEMPERATURE CONVERSION — ${_mathFormat(value)} ($from)');
  sb.writeln('─' * 56);
  sb.writeln('Kelvin:      ${_mathFormat(kelvin)} K');
  sb.writeln('Celsius:     ${_mathFormat(celsius)} °C');
  sb.writeln('Fahrenheit:  ${_mathFormat(fahrenheit)} °F');
  sb.writeln('Rankine:     ${_mathFormat(kelvin * 9 / 5)} °R');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${_mathFormat(value)} $from = ${_mathFormat(celsius)} °C = ${_mathFormat(fahrenheit)} °F = ${_mathFormat(kelvin)} K.',
    meta: {'kelvin': kelvin, 'celsius': celsius, 'fahrenheit': fahrenheit},
  );
}

// ── Time calculator ──────────────────────────────────────────────────────

String _mathFormatDate(DateTime dt) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${dt.year.toString().padLeft(4, '0')}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
}

TptResult _mathTimeCalc(Map<String, dynamic> v) {
  final raw = _s(v, 'input').trim();
  final offsetHours = _d(v, 'timezoneOffset', 0);
  final addAmount = _d(v, 'addAmount', 1);
  final addUnit = _s(v, 'addUnit', 'days');
  late DateTime base;
  if (raw.isEmpty) {
    base = DateTime.now();
  } else {
    final asNum = double.tryParse(raw);
    if (asNum != null && RegExp(r'^-?\d+(\.\d+)?$').hasMatch(raw)) {
      final absVal = asNum.abs();
      if (absVal >= 1e12) {
        // Milliseconds (or beyond) — treat as milliseconds.
        base = DateTime.fromMillisecondsSinceEpoch(asNum.round(), isUtc: true);
      } else if (absVal >= 1e9) {
        base = DateTime.fromMillisecondsSinceEpoch((asNum * 1000).round(), isUtc: true);
      } else {
        base = DateTime.fromMillisecondsSinceEpoch((asNum * 1000).round(), isUtc: true);
      }
    } else {
      final parsed = DateTime.tryParse(raw) ??
          DateTime.tryParse(raw.replaceAll(' ', 'T'));
      if (parsed == null) {
        throw ArgumentError('Could not parse date/time: "$raw". Use Unix seconds/ms or ISO-8601.');
      }
      base = parsed;
    }
  }
  final shifted = base.add(Duration(milliseconds: (offsetHours * 3600000).round()));
  DateTime added;
  switch (addUnit) {
    case 'minutes':
      added = shifted.add(Duration(minutes: addAmount.round()));
      break;
    case 'hours':
      added = shifted.add(Duration(hours: addAmount.round()));
      break;
    case 'weeks':
      added = shifted.add(Duration(days: (addAmount * 7).round()));
      break;
    case 'months':
      added = DateTime(shifted.year, shifted.month + addAmount.round(), shifted.day,
          shifted.hour, shifted.minute, shifted.second);
      break;
    case 'years':
      added = DateTime(shifted.year + addAmount.round(), shifted.month, shifted.day,
          shifted.hour, shifted.minute, shifted.second);
      break;
    case 'days':
    default:
      added = shifted.add(Duration(days: addAmount.round()));
  }
  final sb = StringBuffer();
  sb.writeln('DATE / TIME');
  sb.writeln('─' * 56);
  sb.writeln('Input (UTC):        ${_mathFormatDate(base.toUtc())} UTC');
  sb.writeln('Shifted (UTC${offsetHours >= 0 ? '+' : ''}${_mathFormat(offsetHours)}h): ${_mathFormatDate(shifted)}');
  sb.writeln('Unix seconds:       ${shifted.millisecondsSinceEpoch ~/ 1000}');
  sb.writeln('Unix milliseconds:  ${shifted.millisecondsSinceEpoch}');
  sb.writeln('');
  sb.writeln('After ${_mathFormat(addAmount)} $addUnit from the shifted time:');
  sb.writeln('  ${_mathFormatDate(added)}');
  return TptResult(
    output: sb.toString().trimRight(),
    detail: 'Shifted time ${_mathFormatDate(shifted)}; plus ${_mathFormat(addAmount)} $addUnit = ${_mathFormatDate(added)}.',
    meta: {
      'utc': base.toUtc().toIso8601String(),
      'shifted': shifted.toIso8601String(),
      'added': added.toIso8601String(),
      'unixSeconds': shifted.millisecondsSinceEpoch ~/ 1000,
    },
  );
}

// ── Unit converter ───────────────────────────────────────────────────────

const Map<String, Map<String, double>> _mathUnitFactors = {
  'length': {
    'meter': 1, 'metre': 1, 'm': 1,
    'kilometer': 1000, 'kilometre': 1000, 'km': 1000,
    'centimeter': 0.01, 'centimetre': 0.01, 'cm': 0.01,
    'millimeter': 0.001, 'millimetre': 0.001, 'mm': 0.001,
    'micrometer': 1e-6, 'micrometre': 1e-6, 'um': 1e-6, 'µm': 1e-6,
    'nanometer': 1e-9, 'nanometre': 1e-9, 'nm': 1e-9,
    'mile': 1609.344, 'mi': 1609.344,
    'yard': 0.9144, 'yd': 0.9144,
    'foot': 0.3048, 'feet': 0.3048, 'ft': 0.3048,
    'inch': 0.0254, 'in': 0.0254,
    'nautical mile': 1852, 'nmi': 1852,
    'light year': 9460730472580800, 'ly': 9460730472580800,
    'astronomical unit': 149597870700, 'au': 149597870700,
  },
  'weight': {
    'kilogram': 1, 'kg': 1,
    'gram': 0.001, 'g': 0.001,
    'milligram': 1e-6, 'mg': 1e-6,
    'metric ton': 1000, 'tonne': 1000, 't': 1000,
    'pound': 0.45359237, 'lb': 0.45359237,
    'ounce': 0.028349523125, 'oz': 0.028349523125,
    'stone': 6.35029318, 'st': 6.35029318,
    'carat': 0.0002, 'ct': 0.0002,
  },
  'data': {
    'bit': 0.125, 'b': 0.125,
    'byte': 1,
    'kilobyte': 1000, 'kb': 1000,
    'megabyte': 1000000, 'mb': 1000000,
    'gigabyte': 1000000000, 'gb': 1000000000,
    'terabyte': 1000000000000, 'tb': 1000000000000,
    'petabyte': 1000000000000000, 'pb': 1000000000000000,
    'kibibyte': 1024, 'kib': 1024,
    'mebibyte': 1048576, 'mib': 1048576,
    'gibibyte': 1073741824, 'gib': 1073741824,
    'tebibyte': 1099511627776, 'tib': 1099511627776,
  },
  'speed': {
    'meter per second': 1, 'm/s': 1, 'metre per second': 1,
    'kilometer per hour': 1 / 3.6, 'km/h': 1 / 3.6, 'kph': 1 / 3.6,
    'mile per hour': 0.44704, 'mph': 0.44704,
    'foot per second': 0.3048, 'ft/s': 0.3048, 'fps': 0.3048,
    'knot': 0.514444444, 'kn': 0.514444444, 'kt': 0.514444444,
  },
  'area': {
    'square meter': 1, 'square metre': 1, 'm2': 1, 'm²': 1,
    'square kilometer': 1000000, 'km2': 1000000, 'km²': 1000000,
    'hectare': 10000, 'ha': 10000,
    'acre': 4046.8564224, 'ac': 4046.8564224,
    'square mile': 2589988.110336, 'mi2': 2589988.110336, 'mi²': 2589988.110336,
    'square foot': 0.09290304, 'ft2': 0.09290304, 'ft²': 0.09290304,
    'square inch': 0.00064516, 'in2': 0.00064516, 'in²': 0.00064516,
    'are': 100,
  },
  'volume': {
    'cubic meter': 1, 'cubic metre': 1, 'm3': 1, 'm³': 1,
    'liter': 0.001, 'litre': 0.001, 'l': 0.001,
    'milliliter': 1e-6, 'millilitre': 1e-6, 'ml': 1e-6,
    'cubic centimeter': 1e-6, 'cm3': 1e-6, 'cm³': 1e-6, 'cc': 1e-6,
    'gallon (us)': 0.003785411784, 'gal': 0.003785411784,
    'gallon (uk)': 0.00454609,
    'quart': 0.000946352946,
    'pint': 0.000473176473,
    'cup': 0.0002365882365,
    'fluid ounce': 2.95735295625e-5, 'fl oz': 2.95735295625e-5,
    'tablespoon': 1.478676478125e-5, 'tbsp': 1.478676478125e-5,
    'teaspoon': 4.92892159375e-6, 'tsp': 4.92892159375e-6,
  },
  'time': {
    'second': 1, 'sec': 1, 's': 1,
    'millisecond': 0.001, 'ms': 0.001,
    'microsecond': 1e-6, 'us': 1e-6, 'µs': 1e-6,
    'minute': 60, 'min': 60,
    'hour': 3600, 'h': 3600, 'hr': 3600,
    'day': 86400, 'd': 86400,
    'week': 604800, 'wk': 604800,
    'month': 2592000,
    'year': 31557600, 'yr': 31557600,
  },
};

String _mathNormalizeUnit(String raw) {
  var u = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (u.endsWith('s') && u.length > 2) {
    final singular = u.substring(0, u.length - 1);
    if (!_mathUnitFactors.values.any((m) => m.containsKey(singular))) {
      u = singular;
    } else {
      u = singular;
    }
  }
  return u;
}

TptResult _mathUnitConverter(Map<String, dynamic> v) {
  final category = _s(v, 'category', 'length').toLowerCase();
  final value = _mathParseNum(_s(v, 'value', '1'), 'Value');
  final fromRaw = _s(v, 'fromUnit', 'meter');
  final toRaw = _s(v, 'toUnit', 'foot');
  final from = _mathNormalizeUnit(fromRaw);
  final to = _mathNormalizeUnit(toRaw);

  if (category == 'temperature') {
    double toCelsius(double val, String unit) {
      switch (unit) {
        case 'kelvin':
        case 'k':
          return val - 273.15;
        case 'fahrenheit':
        case 'f':
        case '°f':
          return (val - 32) * 5 / 9;
        case 'celsius':
        case 'c':
        case '°c':
        default:
          return val;
      }
    }
    double fromCelsius(double c, String unit) {
      switch (unit) {
        case 'kelvin':
        case 'k':
          return c + 273.15;
        case 'fahrenheit':
        case 'f':
        case '°f':
          return c * 9 / 5 + 32;
        default:
          return c;
      }
    }
    final c = toCelsius(value, from);
    final result = fromCelsius(c, to);
    return TptResult(
      output: '${_mathFormat(value)} $fromRaw = ${_mathFormat(result)} $toRaw\n\nKelvin: ${_mathFormat(c + 273.15)} K\nCelsius: ${_mathFormat(c)} °C\nFahrenheit: ${_mathFormat(c * 9 / 5 + 32)} °F',
      detail: '${_mathFormat(value)} $fromRaw = ${_mathFormat(result)} $toRaw.',
      meta: {'result': result, 'category': category},
    );
  }

  final table = _mathUnitFactors[category];
  if (table == null) throw ArgumentError('Unknown category: $category');
  final fromFactor = table[from];
  final toFactor = table[to];
  if (fromFactor == null) {
    throw ArgumentError('Unknown $category unit "$fromRaw". Available: ${table.keys.take(12).join(', ')}…');
  }
  if (toFactor == null) {
    throw ArgumentError('Unknown $category unit "$toRaw". Available: ${table.keys.take(12).join(', ')}…');
  }
  final base = value * fromFactor;
  final result = base / toFactor;
  return TptResult(
    output: '${_mathFormat(value)} $fromRaw = ${_mathFormat(result)} $toRaw',
    detail: '${_mathFormat(value)} $fromRaw = ${_mathFormat(result)} $toRaw.',
    meta: {'result': result, 'category': category, 'base': base},
  );
}
