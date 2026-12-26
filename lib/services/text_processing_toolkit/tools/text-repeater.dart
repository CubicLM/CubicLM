part of '../../text_processing_toolkit_service.dart';

/// Text Repeater — tool implementation (text-repeater).

TptResult _tptTextRepeater(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final times = _i(v, 'times', 5).clamp(0, 100000);
  final mode = _s(v, 'mode', 'inline');
  final sepRaw = _s(v, 'sep', ' ');
  final randomSep = _b(v, 'randomSep');
  final prefix = _s(v, 'prefix');
  final suffix = _s(v, 'suffix');
  final numbered = _b(v, 'numbered');

  String unescape(String s) => s
      .replaceAll(r'\n', '\n')
      .replaceAll(r'\t', '\t')
      .replaceAll(r'\r', '\r');

  final sep = unescape(sepRaw);
  final estimated =
      times * (prefix.length + input.length + suffix.length + sep.length + 16);
  if (estimated > 1000000) {
    throw ArgumentError(
        'That would produce over 1,000,000 characters. Reduce the repeat count or shorten the text.');
  }
  final parts = <String>[];
  for (var i = 0; i < times; i++) {
    var piece = '$prefix$input$suffix';
    if (numbered) {
      piece = '${i + 1}. $piece';
    }
    parts.add(piece);
  }
  String joiner;
  switch (mode) {
    case 'line-by-line':
      joiner = '\n';
    case 'paragraph':
      joiner = '\n\n';
    default:
      if (randomSep) {
        const variants = [' ', '  ', '\t', ' | ', ' · '];
        final rnd = math.Random(times + input.length);
        final sb = StringBuffer();
        for (var i = 0; i < parts.length; i++) {
          if (i > 0) sb.write(variants[rnd.nextInt(variants.length)]);
          sb.write(parts[i]);
        }
        return TptResult(output: sb.toString(), detail: 'Repeated $times times.');
      }
      joiner = sep;
  }
  return TptResult(
    output: parts.join(joiner),
    detail: 'Repeated $times time${times == 1 ? '' : 's'} in ${mode.replaceAll('-', ' ')} mode.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsTextRepeater() => [
        _txt('input', 'Text', def: 'ha'),
        _num('times', 'Times', def: 5, min: 0, max: 100000),
        _choice('mode', 'Mode', 'inline|line-by-line|paragraph'),
        _txt('sep', 'Separator', def: ' ', hint: r'Use \n or \t'),
        _bool('randomSep', 'Random separator case'),
        _txt('prefix', 'Prefix per copy'),
        _txt('suffix', 'Suffix per copy'),
        _bool('numbered', 'Number each copy'),
      ];
