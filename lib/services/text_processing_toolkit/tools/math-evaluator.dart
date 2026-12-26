part of '../../text_processing_toolkit_service.dart';

/// Math Evaluator — tool implementation (math-evaluator).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsMathEvaluator() => [
        _mult('input', 'Expression', def: 'sin(pi/4)^2 + cos(pi/4)^2', rows: 3),
        _choice('angleMode', 'Angle mode', 'rad|deg', def: 'rad'),
        _bool('showSteps', 'Show parsed details', def: true),
      ];
