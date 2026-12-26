part of '../../text_processing_toolkit_service.dart';

/// Scientific Calculator — tool implementation (sci-calc).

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

/// Declarative fields for this tool.
List<TptField> _tptFieldsSciCalc() => [];
