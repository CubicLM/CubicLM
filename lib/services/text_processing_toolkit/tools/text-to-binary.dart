part of '../../text_processing_toolkit_service.dart';

/// Text to ASCII Binary — tool implementation (text-to-binary).

TptResult _tptTextToBinaryTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'text-to-binary');
  if (mode == 'binary-to-text') {
    final clean = input.replaceAll(RegExp(r'[^01]'), '');
    if (clean.length % 8 != 0) {
      throw ArgumentError('Invalid binary string: bit count must be a multiple of 8.');
    }
    final sb = StringBuffer();
    for (var i = 0; i < clean.length; i += 8) {
      sb.writeCharCode(int.parse(clean.substring(i, i + 8), radix: 2));
    }
    return TptResult(
      output: sb.toString(),
      detail: 'Converted ${clean.length ~/ 8} byte${clean.length == 8 ? '' : 's'} to text.',
    );
  }
  final bytes = utf8.encode(input);
  final out = bytes.map((b) => b.toRadixString(2).padLeft(8, '0')).join(' ');
  return TptResult(
    output: out,
    detail: 'Converted ${bytes.length} byte${bytes.length == 1 ? '' : 's'} to ASCII binary.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsTextToBinary() => [
        _mult('input', 'Input', def: 'Hello CubicLM'),
        _choice('mode', 'Mode', 'text-to-binary|binary-to-text',
            def: 'text-to-binary'),
      ];
