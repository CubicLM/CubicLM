part of '../../text_processing_toolkit_service.dart';

/// XML ↔ JSON — tool implementation (xml-to-json).

dynamic _tptXmlElementToJson(XmlElement el) {
  final attrs = <String, String>{
    for (final a in el.attributes) a.name.qualified: a.value,
  };
  final elementChildren = el.children.whereType<XmlElement>().toList();
  final texts = el.children
      .where((c) => c is XmlText || c is XmlCDATA)
      .map((c) => c is XmlText ? c.value.trim() : (c as XmlCDATA).value)
      .where((t) => t.isNotEmpty)
      .toList();
  if (elementChildren.isEmpty) {
    if (attrs.isEmpty && texts.length == 1) return texts.first;
    if (attrs.isEmpty && texts.isEmpty) return '';
    final out = <String, dynamic>{};
    if (attrs.isNotEmpty) out['@attributes'] = attrs;
    if (texts.isNotEmpty) out['#text'] = texts.join(' ');
    return out;
  }
  final out = <String, dynamic>{};
  if (attrs.isNotEmpty) out['@attributes'] = attrs;
  for (final child in elementChildren) {
    final name = child.name.qualified;
    final val = _tptXmlElementToJson(child);
    if (out.containsKey(name)) {
      final existing = out[name];
      if (existing is List) {
        existing.add(val);
      } else {
        out[name] = [existing, val];
      }
    } else {
      out[name] = val;
    }
  }
  if (texts.isNotEmpty) out['#text'] = texts.join(' ');
  return out;
}

TptResult _tptXmlToJsonTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  if (input.trim().isEmpty) throw ArgumentError('Enter XML input.');
  final doc = _xmlParseOrThrow(input);
  final root = doc.rootElement;
  final json = _tptXmlElementToJson(root);
  final out = const JsonEncoder.withIndent('  ').convert(json);
  var nodes = 0;
  void count(XmlElement e) {
    nodes++;
    for (final c in e.children.whereType<XmlElement>()) {
      count(c);
    }
  }

  count(root);
  return TptResult(
    output: out,
    detail: 'Converted XML <${root.name.qualified}> ($nodes element${nodes == 1 ? '' : 's'}) to JSON.',
  );
}

// ── JSON ↔ CSV (Converters entry) ────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsXmlToJson() => [
        _mult('input', 'XML input',
            def:
                '<root>\n  <person id="1">\n    <name>Alice</name>\n    <age>30</age>\n  </person>\n</root>'),
      ];
