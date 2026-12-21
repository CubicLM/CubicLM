part of 'slide_pptx.dart';

String _unescapeXml(String s) => s
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'");

/// Speaker notes for slide [n] (ppt/notesSlides/notesSlideN.xml), '' if none.
String _pptxNotes(Archive archive, int n) {
  try {
    final f = archive.files.firstWhere(
      (e) => e.name == 'ppt/notesSlides/notesSlide$n.xml',
      orElse: () => throw StateError('no notes'),
    );
    final xmlStr = utf8.decode(f.content as List<int>, allowMalformed: true);
    return _pptxTexts(xmlStr)
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .join('\n');
  } catch (_) {
    return '';
  }
}

List<int> _buildSlideRels({required bool hasNotes, required int? imageId, required int slideId, int? logoMediaId}) {
  final builder = XmlBuilder();
  builder.processing('xml', 'version="1.0" encoding="UTF-8"');
  builder.element('Relationships', namespaces: {'http://schemas.openxmlformats.org/package/2006/relationships': ''}, nest: () {
    builder.element('Relationship', attributes: {'Id': 'rId1', 'Type': 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout', 'Target': '../slideLayouts/slideLayout1.xml'});
    int nextId = 2;
    if (imageId != null) {
      builder.element('Relationship', attributes: {
        'Id': 'rId$nextId', 
        'Type': 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/image', 
        'Target': '../media/image$imageId.png'
      });
      nextId++;
    }
    if (hasNotes) {
      builder.element('Relationship', attributes: {
        'Id': 'rId$nextId', 
        'Type': 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/notesSlide', 
        'Target': '../notesSlides/notesSlide$slideId.xml'
      });
    }
    if (logoMediaId != null) {
      builder.element('Relationship', attributes: {
        'Id': 'rId10', 
        'Type': 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/image', 
        'Target': '../media/image$logoMediaId.png'
      });
    }
  });
  return _utf8(builder.buildDocument().toXmlString(pretty: false));
}

List<int> _buildNotesSlide(Slide slide) {
  const xml = '''<?xml version="1.0" encoding="UTF-8"?>
<p:notes xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:cSld>
    <p:spTree>
      <p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>
      <p:grpSpPr/>
      <p:sp>
        <p:nvSpPr><p:cNvPr id="2" name="Notes Placeholder"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>
        <p:spPr><a:xfrm><a:off x="685800" y="4572000"/><a:ext cx="5486400" cy="4114800"/></a:xfrm></p:spPr>
        <p:txBody>
          <a:bodyPr/>
          <a:lstStyle/>
          <a:p><a:r><a:rPr sz="1200"/><a:t>__NOTES__</a:t></a:r></a:p>
        </p:txBody>
      </p:sp>
    </p:spTree>
  </p:cSld>
</p:notes>''';
  return _utf8(xml.replaceFirst('__NOTES__', _escapeXml(slide.notes)));
}

List<int> _buildNotesRels(int slideId) {
  final builder = XmlBuilder();
  builder.processing('xml', 'version="1.0" encoding="UTF-8"');
  builder.element('Relationships', namespaces: {'http://schemas.openxmlformats.org/package/2006/relationships': ''}, nest: () {
    builder.element('Relationship', attributes: {'Id': 'rId1', 'Type': 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide', 'Target': '../slides/slide$slideId.xml'});
  });
  return _utf8(builder.buildDocument().toXmlString(pretty: false));
}
