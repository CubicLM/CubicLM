part of '../../text_processing_toolkit_service.dart';

/// Case Converter — tool implementation (case-converter).

TptResult _tptCaseConverter(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'upper');
  final words = _splitWords(input);
  final lower = words.map((w) => w.toLowerCase()).toList();
  String cap(String w) =>
      w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}';
  String out;
  switch (mode) {
    case 'lower':
      out = input.toLowerCase();
    case 'title':
      out = _titleCase(input);
    case 'sentence':
      final t = input.trim().toLowerCase();
      out = t.isEmpty ? '' : '${t[0].toUpperCase()}${t.substring(1)}';
    case 'camel':
      out = words.isEmpty
          ? ''
          : lower.first + words.skip(1).map(cap).join();
    case 'pascal':
      out = words.map(cap).join();
    case 'snake':
      out = lower.join('_');
    case 'kebab':
      out = lower.join('-');
    case 'constant':
      out = lower.join('_').toUpperCase();
    case 'dot':
      out = lower.join('.');
    case 'path':
      out = '/${lower.join('/')}';
    case 'header':
      out = words.map(cap).join('-');
    case 'no':
      out = lower.join();
    case 'alternate':
      final sb = StringBuffer();
      var upper = true;
      for (final ch in input.split('')) {
        if (RegExp(r'[A-Za-z]').hasMatch(ch)) {
          sb.write(upper ? ch.toUpperCase() : ch.toLowerCase());
          upper = !upper;
        } else {
          sb.write(ch);
        }
      }
      out = sb.toString();
    case 'inverse':
      out = input
          .split('')
          .map((c) => c == c.toUpperCase() ? c.toLowerCase() : c.toUpperCase())
          .join();
    case 'mocking':
      final sb = StringBuffer();
      var upper = true;
      for (final ch in input.split('')) {
        if (RegExp(r'[A-Za-z]').hasMatch(ch)) {
          sb.write(upper ? ch.toLowerCase() : ch.toUpperCase());
          upper = !upper;
        } else {
          sb.write(ch);
        }
      }
      out = sb.toString();
    default:
      out = input.toUpperCase();
  }
  var label = mode;
  switch (mode) {
    case 'alternate':
      label = 'aLtErNaTiNg CaSe';
    case 'mocking':
      label = 'mOcKiNg SpOnGeBoB cAsE';
    case 'no':
      label = 'no separator';
  }
  return TptResult(output: out, detail: 'Converted to ${label.replaceAll('-', ' ')} case.');
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsCaseConverter() => [
        _mult('input', 'Input', def: 'hello world from CubicLM'),
        _choice('mode', 'Case style',
            'upper|lower|title|sentence|camel|pascal|snake|kebab|constant|dot|alternate|inverse|header|no|path|mocking',
            def: 'upper'),
      ];
