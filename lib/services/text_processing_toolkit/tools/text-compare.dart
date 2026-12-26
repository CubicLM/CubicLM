part of '../../text_processing_toolkit_service.dart';

/// Text Compare — tool implementation (text-compare).

List<MapEntry<String, String>> _tptDiffLcs(List<String> a, List<String> b) {
  final n = a.length, m = b.length;
  final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      dp[i][j] = a[i] == b[j]
          ? dp[i + 1][j + 1] + 1
          : math.max(dp[i + 1][j], dp[i][j + 1]);
    }
  }
  final out = <MapEntry<String, String>>[];
  var i = 0, j = 0;
  while (i < n && j < m) {
    if (a[i] == b[j]) {
      out.add(MapEntry(' ', a[i]));
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      out.add(MapEntry('-', a[i]));
      i++;
    } else {
      out.add(MapEntry('+', b[j]));
      j++;
    }
  }
  while (i < n) {
    out.add(MapEntry('-', a[i++]));
  }
  while (j < m) {
    out.add(MapEntry('+', b[j++]));
  }
  return out;
}

TptResult _tptTextCompare(Map<String, dynamic> v) {
  final aRaw = _s(v, 'a');
  final bRaw = _s(v, 'b');
  final mode = _s(v, 'mode', 'lines');
  List<String> tokenize(String s) => mode == 'words'
      ? RegExp(r'\S+').allMatches(s).map((m) => m[0]!).toList()
      : s.split('\n');
  final a = tokenize(aRaw), b = tokenize(bRaw);
  if (a.length + b.length > 4000) {
    // Avoid expensive quadratic memory on huge inputs: simple prefix/suffix.
    if (aRaw == bRaw) {
      return const TptResult(output: '  (identical)', detail: 'No differences.');
    }
    final sb = StringBuffer();
    for (final x in a) {
      sb.writeln('- $x');
    }
    for (final x in b) {
      sb.writeln('+ $x');
    }
    return TptResult(output: sb.toString().trimRight(), detail: 'Inputs differ.');
  }
  final diff = _tptDiffLcs(a, b);
  var added = 0, removed = 0, same = 0;
  final sb = StringBuffer();
  for (final d in diff) {
    if (d.key == '+') added++;
    if (d.key == '-') removed++;
    if (d.key == ' ') same++;
    sb.writeln('${d.key} ${d.value}');
  }
  final label = mode == 'words' ? 'words' : 'lines';
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '$added $label added, $removed removed, $same unchanged.',
    meta: {'added': added, 'removed': removed, 'unchanged': same},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsTextCompare() => [
        _mult('a', 'Original text', def: 'The quick brown fox\njumps over the dog\nLine three'),
        _mult('b', 'Changed text', def: 'The quick red fox\njumps over the dog\nLine three\nLine four'),
        _choice('mode', 'Compare by', 'lines|words'),
      ];
