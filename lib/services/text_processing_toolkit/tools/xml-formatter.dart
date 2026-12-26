part of '../../text_processing_toolkit_service.dart';

/// XML Formatter — tool implementation (xml-formatter).

String _tptXmlCompactNode(XmlNode node) {
  if (node is XmlElement) {
    final attrs = node.attributes
        .map((a) => ' ${a.name.qualified}="${_tptXmlAttrEscape(a.value)}"')
        .join();
    final children = node.children
        .where((c) => !(c is XmlText && c.value.trim().isEmpty))
        .map(_tptXmlCompactNode)
        .join();
    final tag = node.name.qualified;
    if (children.isEmpty) {
      return node.children.isEmpty ? '<$tag$attrs/>' : '<$tag$attrs></$tag>';
    }
    return '<$tag$attrs>$children</$tag>';
  }
  if (node is XmlText) return _tptXmlTextEscape(node.value);
  if (node is XmlCDATA) return '<![CDATA[${node.value}]]>';
  if (node is XmlComment) return '<!--${node.value}-->';
  if (node is XmlDeclaration) {
    final attrs = node.attributes
        .map((a) => ' ${a.name.qualified}="${_tptXmlAttrEscape(a.value)}"')
        .join();
    return '<?xml$attrs?>';
  }
  if (node is XmlProcessing) {
    return '<?${node.target}${node.value.isEmpty ? '' : ' ${node.value}'}?>';
  }
  if (node is XmlDoctype) return node.toXmlString();
  return node.toXmlString();
}

void _tptXmlWriteNode(
  XmlNode node,
  int level,
  StringBuffer out,
  int indentSize,
  bool collapse,
) {
  final pad = ' ' * (level * indentSize);
  if (node is XmlElement) {
    final tag = node.name.qualified;
    final attrs = node.attributes
        .map((a) => ' ${a.name.qualified}="${_tptXmlAttrEscape(a.value)}"')
        .join();
    final rawChildren = node.children;
    if (rawChildren.isEmpty) {
      out.writeln('$pad<$tag$attrs/>');
      return;
    }
    if (collapse &&
        rawChildren.length == 1 &&
        rawChildren.first is XmlText &&
        !rawChildren.first.toString().contains('\n')) {
      final txt = (rawChildren.first as XmlText).value;
      if (txt.trim().isNotEmpty || txt.isEmpty) {
        out.writeln('$pad<$tag$attrs>${_tptXmlTextEscape(txt)}</$tag>');
        return;
      }
    }
    final hasElement = rawChildren.any((c) => c is XmlElement || c is XmlComment || c is XmlCDATA);
    final meaningful = rawChildren.where((c) => !(c is XmlText && c.value.trim().isEmpty)).toList();
    if (!hasElement) {
      final txt = rawChildren.map((c) => c is XmlText ? c.value : c.toString()).join().trim();
      out.writeln('$pad<$tag$attrs>${_tptXmlTextEscape(txt)}</$tag>');
      return;
    }
    out.writeln('$pad<$tag$attrs>');
    for (final c in meaningful) {
      if (c is XmlText) {
        final t = c.value.trim();
        if (t.isNotEmpty) out.writeln('${' ' * ((level + 1) * indentSize)}${_tptXmlTextEscape(t)}');
      } else {
        _tptXmlWriteNode(c, level + 1, out, indentSize, collapse);
      }
    }
    out.writeln('$pad</$tag>');
    return;
  }
  if (node is XmlText) {
    final t = node.value.trim();
    if (t.isNotEmpty) out.writeln('$pad${_tptXmlTextEscape(t)}');
  } else if (node is XmlComment) {
    out.writeln('$pad<!--${node.value}-->');
  } else if (node is XmlCDATA) {
    out.writeln('$pad<![CDATA[${node.value}]]>');
  } else if (node is XmlDeclaration) {
    out.writeln('$pad${_tptXmlCompactNode(node)}');
  } else if (node is XmlDoctype) {
    out.writeln('$pad${node.toXmlString()}');
  } else {
    out.writeln('$pad${node.toXmlString()}');
  }
}

String _tptFormatXml(String input, int indentSize, bool collapse, {bool minify = false}) {
  final doc = _xmlParseOrThrow(input);
  if (minify) {
    return doc.children
        .where((c) => !(c is XmlText && c.value.trim().isEmpty))
        .map(_tptXmlCompactNode)
        .join();
  }
  final out = StringBuffer();
  for (final n in doc.children) {
    if (n is XmlText && n.value.trim().isEmpty) continue;
    _tptXmlWriteNode(n, 0, out, indentSize, collapse);
  }
  return out.toString().trimRight();
}

TptResult _tptXmlFormatter(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final indent = _i(v, 'indentSize', 2).clamp(0, 8);
  final collapse = _b(v, 'collapseContent', true);
  final minify = _s(v, 'mode', 'format') == 'minify';
  final out = _tptFormatXml(input, indent, collapse, minify: minify);
  return TptResult(
    output: out,
    detail: minify ? 'XML minified.' : 'XML formatted with $indent-space indent.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsXmlFormatter() => [
        _mult('input', 'XML input',
            def: '<hello><world>foo</world><world>bar</world></hello>'),
        _num('indentSize', 'Indent size', def: 2, min: 0, max: 8),
        _bool('collapseContent', 'Collapse short text content', def: true),
        _choice('mode', 'Mode', 'format|minify', def: 'format'),
      ];
