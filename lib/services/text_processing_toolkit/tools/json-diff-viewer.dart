part of '../../text_processing_toolkit_service.dart';

/// JSON Diff Viewer — tool implementation (json-diff-viewer).

void _tptJsonFlatten(dynamic value, String path, Map<String, String> out) {
  if (value == null) {
    out[path] = 'null';
    return;
  }
  if (value is Map) {
    for (final e in value.entries) {
      final k = e.key.toString();
      _tptJsonFlatten(e.value, path.isEmpty ? k : '$path.$k', out);
    }
    return;
  }
  if (value is List) {
    for (var i = 0; i < value.length; i++) {
      _tptJsonFlatten(value[i], '$path[$i]', out);
    }
    return;
  }
  out[path] = jsonEncode(value);
}

TptResult _tptJsonDiffViewer(Map<String, dynamic> v) {
  final leftRaw = _s(v, 'left');
  final rightRaw = _s(v, 'right');
  dynamic left, right;
  try {
    left = jsonDecode(leftRaw);
  } catch (e) {
    throw ArgumentError('Invalid left JSON: $e');
  }
  try {
    right = jsonDecode(rightRaw);
  } catch (e) {
    throw ArgumentError('Invalid right JSON: $e');
  }
  final a = <String, String>{};
  final b = <String, String>{};
  _tptJsonFlatten(left, '', a);
  _tptJsonFlatten(right, '', b);
  final keys = <String>{...a.keys, ...b.keys}.toList()..sort();
  final added = <String>[];
  final removed = <String>[];
  final changed = <String>[];
  final unchanged = <String>[];
  for (final key in keys) {
    if (!a.containsKey(key)) {
      added.add('+ $key: ${b[key]}');
    } else if (!b.containsKey(key)) {
      removed.add('- $key: ${a[key]}');
    } else if (a[key] != b[key]) {
      changed.add('~ $key: ${a[key]} → ${b[key]}');
    } else {
      unchanged.add(key);
    }
  }
  final sb = StringBuffer();
  final totalChanges = added.length + removed.length + changed.length;
  sb.writeln('JSON DIFF — $totalChanges change${totalChanges == 1 ? '' : 's'} '
      '(${unchanged.length} unchanged, ${keys.length} total fields)');
  sb.writeln('─' * 60);
  for (final l in added) {
    sb.writeln(l);
  }
  for (final l in removed) {
    sb.writeln(l);
  }
  for (final l in changed) {
    sb.writeln(l);
  }
  if (totalChanges == 0) {
    sb.writeln('No differences found — the JSON documents are structurally equal.');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: totalChanges == 0
        ? 'JSON documents are identical (${keys.length} fields compared).'
        : '$totalChanges difference${totalChanges == 1 ? '' : 's'}: ${added.length} added, ${removed.length} removed, ${changed.length} changed.',
    meta: {
      'added': added.length,
      'removed': removed.length,
      'changed': changed.length,
      'unchanged': unchanged.length,
    },
  );
}

// ── MIME types lookup ────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsJsonDiffViewer() => [
        _mult('left', 'Left JSON',
            def: '{"name":"Alice","age":30,"roles":["admin","user"],"active":true}',
            rows: 3),
        _mult('right', 'Right JSON',
            def: '{"name":"Alice","age":31,"roles":["admin","editor"],"active":true,"city":"Dhaka"}',
            rows: 3),
      ];
