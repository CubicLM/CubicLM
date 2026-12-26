part of '../../text_processing_toolkit_service.dart';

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

String _mathFormat(double v) {
  if (v.isNaN) return 'NaN';
  if (v.isInfinite) return v > 0 ? 'Infinity' : '-Infinity';
  if (v == v.roundToDouble() && v.abs() < 1e15) return v.round().toString();
  var s = v.toStringAsFixed(10);
  s = s.replaceFirst(RegExp(r'0+$'), '');
  if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  return s;
}

double _mathParseNum(String raw, String label) {
  final cleaned = raw.trim().replaceAll('%', '').replaceAll(',', '');
  final value = double.tryParse(cleaned);
  if (value == null) throw ArgumentError('“$label” must be a number (got "$raw").');
  return value;
}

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

String _mathFormatDate(DateTime dt) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${dt.year.toString().padLeft(4, '0')}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
}
