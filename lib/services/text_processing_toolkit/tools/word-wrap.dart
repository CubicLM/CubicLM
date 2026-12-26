part of '../../text_processing_toolkit_service.dart';

/// Word Wrap — tool implementation (word-wrap).

TptResult _tptWordWrap(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final width = _i(v, 'width', 40).clamp(1, 1000);
  final breakLong = _b(v, 'breakLong', true);
  final outLines = <String>[];
  for (final para in input.split('\n')) {
    if (para.trim().isEmpty) {
      outLines.add('');
      continue;
    }
    final words = para.trim().split(RegExp(r'\s+'));
    var cur = '';
    void flush() {
      if (cur.isNotEmpty) {
        outLines.add(cur);
        cur = '';
      }
    }

    for (var word in words) {
      if (breakLong) {
        while (word.length > width) {
          flush();
          outLines.add(word.substring(0, width));
          word = word.substring(width);
        }
      }
      if (cur.isEmpty) {
        cur = word;
      } else if (cur.length + 1 + word.length <= width) {
        cur = '$cur $word';
      } else {
        flush();
        cur = word;
      }
    }
    flush();
  }
  return TptResult(
    output: outLines.join('\n'),
    detail: 'Wrapped to $width characters per line (${outLines.length} lines).',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsWordWrap() => [
        _mult('input', 'Input',
            def:
                'The quick brown fox jumps over the lazy dog and keeps running through the long field.'),
        _num('width', 'Width (characters)', def: 40, min: 1, max: 1000),
        _bool('breakLong', 'Break long words', def: true),
      ];
