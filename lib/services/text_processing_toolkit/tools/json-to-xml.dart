part of '../../text_processing_toolkit_service.dart';

/// JSON ↔ XML — tool implementation (json-to-xml).

String _tptXmlName(String raw) {
  final clean = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9_.\-:]'), '_');
  if (clean.isEmpty) return 'item';
  if (RegExp(r'^[0-9.\-]').hasMatch(clean)) return '_$clean';
  return clean;
}

String _tptJsonToXmlValue(dynamic obj, String name) {
  final tag = _tptXmlName(name);
  if (obj == null) return '<$tag/>';
  if (obj is! Map && obj is! List) {
    return '<$tag>${_tptXmlTextEscape(obj.toString())}</$tag>';
  }
  if (obj is List) {
    if (obj.isEmpty) return '<$tag/>';
    return obj.map((item) => _tptJsonToXmlValue(item, tag)).join('\n');
  }
  final map = obj as Map;
  if (map.isEmpty) return '<$tag/>';
  final attrs = <String>[];
  final children = <String>[];
  for (final e in map.entries) {
    final key = e.key.toString();
    if (key.startsWith('@')) {
      attrs.add(
        ' ${_tptXmlName(key.substring(1))}="${_tptXmlAttrEscape(e.value?.toString() ?? '')}"',
      );
    } else if (key == '#text') {
      continue;
    } else {
      children.add(_tptJsonToXmlValue(e.value, key));
    }
  }
  final attrStr = attrs.join();
  final text = map['#text']?.toString();
  if (children.isEmpty) {
    if (text != null && text.isNotEmpty) {
      return '<$tag$attrStr>${_tptXmlTextEscape(text)}</$tag>';
    }
    return '<$tag$attrStr/>';
  }
  final inner = [
    if (text != null && text.isNotEmpty) _tptXmlTextEscape(text),
    ...children,
  ].join('\n');
  return '<$tag$attrStr>\n$inner\n</$tag>';
}

TptResult _tptJsonToXmlTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  if (input.trim().isEmpty) throw ArgumentError('Enter JSON input.');
  final decoded = _jsonDecodeOrThrow(input, 'JSON');
  final rootName = _s(v, 'rootName', 'root').trim();
  final root = _tptXmlName(rootName.isEmpty ? 'root' : rootName);
  final xml = _tptJsonToXmlValue(decoded, root);
  return TptResult(
    output: xml,
    detail: 'Converted JSON to XML (root <$root>).',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsJsonToXml() => [
        _mult('input', 'JSON input',
            def:
                '{\n  "note": {\n    "to": "Tove",\n    "from": "Jani",\n    "heading": "Reminder",\n    "body": "Hello!"\n  }\n}'),
        _txt('rootName', 'Root element', def: 'root'),
      ];
