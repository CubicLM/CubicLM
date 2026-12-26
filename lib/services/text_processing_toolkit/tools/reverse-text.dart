part of '../../text_processing_toolkit_service.dart';

/// Reverse Text — tool implementation (reverse-text).

TptResult _tptReverseText(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'chars');
  switch (mode) {
    case 'words':
      final parts = input.split(RegExp(r'(\s+)'));
      final words = <String>[], spaces = <String>[];
      for (final p in parts) {
        if (p.isEmpty) continue;
        if (RegExp(r'^\s+$').hasMatch(p)) {
          spaces.add(p);
        } else {
          words.add(p);
        }
      }
      final out = StringBuffer();
      for (var i = 0; i < words.length; i++) {
        out.write(words[words.length - 1 - i]);
        if (i < spaces.length) out.write(spaces[i]);
      }
      return TptResult(output: out.toString(), detail: 'Reversed word order (${words.length} words).');
    case 'lines':
      final lines = input.split('\n');
      return TptResult(output: lines.reversed.join('\n'), detail: 'Reversed ${lines.length} lines.');
    default:
      final runes = input.runes.toList().reversed;
      return TptResult(
        output: String.fromCharCodes(runes),
        detail: 'Reversed ${runes.length} characters.',
      );
  }
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsReverseText() => [
        _mult('input', 'Input', def: 'Hello world\nSecond line'),
        _choice('mode', 'Reverse by', 'chars|words|lines'),
      ];
