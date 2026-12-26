part of '../../text_processing_toolkit_service.dart';

/// Line Numbering — tool implementation (line-numbering).

TptResult _tptLineNumbering(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final start = _i(v, 'start', 1);
  final pad = _b(v, 'pad', true);
  final sep = _s(v, 'sep', '. ');
  final skipEmpty = _b(v, 'skipEmpty');
  final lines = input.split('\n');
  final valid = <int>[];
  for (var i = 0; i < lines.length; i++) {
    if (!skipEmpty || lines[i].isNotEmpty) valid.add(i);
  }
  final maxNum = start + math.max(0, valid.length - 1);
  final digits = maxNum.toString().length;
  final nums = <int, String>{};
  for (var i = 0; i < valid.length; i++) {
    final n = (start + i).toString();
    nums[valid[i]] = pad ? n.padLeft(digits) : n;
  }
  final out = <String>[];
  for (var i = 0; i < lines.length; i++) {
    if (nums.containsKey(i)) {
      out.add('${nums[i]}$sep${lines[i]}');
    } else {
      out.add(lines[i]);
    }
  }
  return TptResult(
    output: out.join('\n'),
    detail: 'Numbered ${valid.length} line${valid.length == 1 ? '' : 's'} starting at $start.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsLineNumbering() => [
        _mult('input', 'Input', def: 'First line\nSecond line\nThird line'),
        _num('start', 'Start at', def: 1, min: 0),
        _bool('pad', 'Pad numbers', def: true),
        _txt('sep', 'Separator', def: '. '),
        _bool('skipEmpty', 'Skip empty lines'),
      ];
