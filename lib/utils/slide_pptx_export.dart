part of 'slide_pptx.dart';

/// Generates a valid .pptx (OpenXML) file from a list of slides.
Future<List<int>> deckToPptx(String topic, List<Slide> slides,
    {SlideDeckTheme? theme, double aspect = 16 / 9}) async {
  // Page geometry follows the deck's chosen slide size:
  // Traditional 16:9 (13.33×7.5in) or Tall 4:3 (10×7.5in). Fluid decks
  // export as Traditional; their flexibility lives in Docs/web views.
  final tall = aspect < 1.6;
  final pageW = tall ? 9144000 : 12192000;
  const pageH = 6858000;
  final archive = Archive();

  final primaryHex = (theme?.primaryColor ?? 'D97757').replaceAll('#', '');
  final bgHex = (theme?.backgroundColor ?? '23232F').replaceAll('#', '');
  final textHex = (theme?.textColor ?? 'F2F0EA').replaceAll('#', '');

  // 1. [Content_Types].xml
  final contentTypesXml = _buildContentTypes(slides);
  archive.addFile(ArchiveFile('[Content_Types].xml', contentTypesXml.length, contentTypesXml));

  // 2. _rels/.rels
  final packageRelsXml = _buildPackageRels();
  archive.addFile(ArchiveFile('_rels/.rels', packageRelsXml.length, packageRelsXml));

  // 3. ppt/presentation.xml
  final presentationXml = _buildPresentation(slides, tall: tall);
  archive.addFile(ArchiveFile('ppt/presentation.xml', presentationXml.length, presentationXml));

  // 4. ppt/_rels/presentation.xml.rels
  final presentationRelsXml = _buildPresentationRels(slides);
  archive.addFile(ArchiveFile('ppt/_rels/presentation.xml.rels', presentationRelsXml.length, presentationRelsXml));

  // 5. ppt/theme/theme1.xml
  final themeXml = _buildTheme(primaryHex, bgHex, textHex);
  archive.addFile(ArchiveFile('ppt/theme/theme1.xml', themeXml.length, themeXml));

  // 6. ppt/slideMasters/slideMaster1.xml and rels
  final slideMasterXml = _buildSlideMaster(bgHex);
  archive.addFile(ArchiveFile('ppt/slideMasters/slideMaster1.xml', slideMasterXml.length, slideMasterXml));
  final slideMasterRelsXml = _buildSlideMasterRels();
  archive.addFile(ArchiveFile('ppt/slideMasters/_rels/slideMaster1.xml.rels', slideMasterRelsXml.length, slideMasterRelsXml));

  // 7. ppt/slideLayouts/slideLayout1.xml and rels
  final slideLayoutXml = _buildSlideLayout();
  archive.addFile(ArchiveFile('ppt/slideLayouts/slideLayout1.xml', slideLayoutXml.length, slideLayoutXml));
  final slideLayoutRelsXml = _buildSlideLayoutRels();
  archive.addFile(ArchiveFile('ppt/slideLayouts/_rels/slideLayout1.xml.rels', slideLayoutRelsXml.length, slideLayoutRelsXml));

  // 8. Slides, Notes, and Media
  int imageIdCounter = 1;
  int? logoMediaId;
  if (theme?.logoBytes != null && theme!.logoBytes!.isNotEmpty) {
    logoMediaId = imageIdCounter++;
    archive.addFile(ArchiveFile('ppt/media/image$logoMediaId.png', theme.logoBytes!.length, theme.logoBytes!));
  }

  for (int i = 0; i < slides.length; i++) {
    final slide = slides[i];
    final slideId = i + 1;
    bool hasNotes = slide.notes.isNotEmpty;
    bool hasImage = slide.imageBytes != null && slide.imageBytes!.isNotEmpty;
    int? currentImageId;

    if (hasImage) {
      currentImageId = imageIdCounter++;
      final imageBytes = slide.imageBytes!;
      archive.addFile(ArchiveFile('ppt/media/image$currentImageId.png', imageBytes.length, imageBytes));
    }

    final slideXml = _buildSlide(slide, currentImageId,
        hasLogo: logoMediaId != null, cxW: pageW, cyH: pageH);
    archive.addFile(ArchiveFile('ppt/slides/slide$slideId.xml', slideXml.length, slideXml));

    final slideRelsXml = _buildSlideRels(hasNotes: hasNotes, imageId: currentImageId, slideId: slideId, logoMediaId: logoMediaId);
    archive.addFile(ArchiveFile('ppt/slides/_rels/slide$slideId.xml.rels', slideRelsXml.length, slideRelsXml));

    if (hasNotes) {
      final notesXml = _buildNotesSlide(slide);
      archive.addFile(ArchiveFile('ppt/notesSlides/notesSlide$slideId.xml', notesXml.length, notesXml));
      
      final notesRelsXml = _buildNotesRels(slideId);
      archive.addFile(ArchiveFile('ppt/notesSlides/_rels/notesSlide$slideId.xml.rels', notesRelsXml.length, notesRelsXml));
    }
  }

  // Encode the archive to zip
  final zipEncoder = ZipEncoder();
  final zipBytes = zipEncoder.encode(archive);
  return zipBytes;
}

// ---------------------------------------------------------------------------
// XML Generators
// ---------------------------------------------------------------------------

List<int> _utf8(String data) => utf8.encode(data);

List<int> _buildContentTypes(List<Slide> slides) {
  final builder = XmlBuilder();
  builder.processing('xml', 'version="1.0" encoding="UTF-8"');
  builder.element('Types', namespaces: {'http://schemas.openxmlformats.org/package/2006/content-types': ''}, nest: () {
    builder.element('Default', attributes: {'Extension': 'png', 'ContentType': 'image/png'});
    builder.element('Default', attributes: {'Extension': 'rels', 'ContentType': 'application/vnd.openxmlformats-package.relationships+xml'});
    builder.element('Default', attributes: {'Extension': 'xml', 'ContentType': 'application/xml'});
    builder.element('Override', attributes: {'PartName': '/ppt/presentation.xml', 'ContentType': 'application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml'});
    builder.element('Override', attributes: {'PartName': '/ppt/slideMasters/slideMaster1.xml', 'ContentType': 'application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml'});
    builder.element('Override', attributes: {'PartName': '/ppt/slideLayouts/slideLayout1.xml', 'ContentType': 'application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml'});
    builder.element('Override', attributes: {'PartName': '/ppt/theme/theme1.xml', 'ContentType': 'application/vnd.openxmlformats-officedocument.theme+xml'});
    
    for (int i = 0; i < slides.length; i++) {
      builder.element('Override', attributes: {
        'PartName': '/ppt/slides/slide${i + 1}.xml', 
        'ContentType': 'application/vnd.openxmlformats-officedocument.presentationml.slide+xml'
      });
      if (slides[i].notes.isNotEmpty) {
        builder.element('Override', attributes: {
          'PartName': '/ppt/notesSlides/notesSlide${i + 1}.xml', 
          'ContentType': 'application/vnd.openxmlformats-officedocument.presentationml.notesSlide+xml'
        });
      }
    }
  });
  return _utf8(builder.buildDocument().toXmlString(pretty: false));
}

List<int> _buildPackageRels() {
  const xml = '''<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>
</Relationships>''';
  return _utf8(xml);
}

List<int> _buildPresentation(List<Slide> slides, {bool tall = false}) {
  final buffer = StringBuffer();
  buffer.write('<?xml version="1.0" encoding="UTF-8"?>');
  buffer.write('<p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">');
  buffer.write('<p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/></p:sldMasterIdLst>');
  buffer.write('<p:sldIdLst>');
  for (int i = 0; i < slides.length; i++) {
    int slideId = 256 + i;
    int rId = i + 2; // rId1 is slideMaster, rId2 is slide1, etc.
    buffer.write('<p:sldId id="$slideId" r:id="rId$rId"/>');
  }
  buffer.write('</p:sldIdLst>');
  // Page size follows the deck's chosen slide size.
  buffer.write(tall
      ? '<p:sldSz cx="9144000" cy="6858000" type="screen4x3"/>'
      : '<p:sldSz cx="12192000" cy="6858000" type="screen16x9"/>');
  buffer.write('<p:notesSz cx="6858000" cy="9144000"/>');
  buffer.write('</p:presentation>');
  return _utf8(buffer.toString());
}

List<int> _buildPresentationRels(List<Slide> slides) {
  final builder = XmlBuilder();
  builder.processing('xml', 'version="1.0" encoding="UTF-8"');
  builder.element('Relationships', namespaces: {'http://schemas.openxmlformats.org/package/2006/relationships': ''}, nest: () {
    builder.element('Relationship', attributes: {'Id': 'rId1', 'Type': 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster', 'Target': 'slideMasters/slideMaster1.xml'});
    for (int i = 0; i < slides.length; i++) {
      int rId = i + 2;
      builder.element('Relationship', attributes: {
        'Id': 'rId$rId', 
        'Type': 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide', 
        'Target': 'slides/slide${i + 1}.xml'
      });
    }
    // Theme is the last relationship
    int themeRId = slides.length + 2;
    builder.element('Relationship', attributes: {
      'Id': 'rId$themeRId', 
      'Type': 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme', 
      'Target': 'theme/theme1.xml'
    });
  });
  return _utf8(builder.buildDocument().toXmlString(pretty: false));
}

List<int> _buildTheme(String primary, String bg, String text) {
  // A minimal valid theme with the specified colors
  final xml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<a:theme xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="CubicLM Theme">
  <a:themeElements>
    <a:clrScheme name="CubicLM">
      <a:dk1><a:sysClr val="windowText" lastClr="000000"/></a:dk1>
      <a:lt1><a:sysClr val="window" lastClr="FFFFFF"/></a:lt1>
      <a:dk2><a:srgbClr val="$text"/></a:dk2>
      <a:lt2><a:srgbClr val="$bg"/></a:lt2>
      <a:accent1><a:srgbClr val="$primary"/></a:accent1>
      <a:accent2><a:srgbClr val="$primary"/></a:accent2>
      <a:accent3><a:srgbClr val="$primary"/></a:accent3>
      <a:accent4><a:srgbClr val="$primary"/></a:accent4>
      <a:accent5><a:srgbClr val="$primary"/></a:accent5>
      <a:accent6><a:srgbClr val="$primary"/></a:accent6>
      <a:hlink><a:srgbClr val="$primary"/></a:hlink>
      <a:folHlink><a:srgbClr val="$primary"/></a:folHlink>
    </a:clrScheme>
    <a:fontScheme name="Office"><a:majorFont><a:latin typeface="Arial"/></a:majorFont><a:minorFont><a:latin typeface="Arial"/></a:minorFont></a:fontScheme>
    <a:fmtScheme name="Office"><a:fillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:fillStyleLst><a:lnStyleLst><a:ln w="9525"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln></a:lnStyleLst><a:effectStyleLst><a:effectStyle><a:effectLst/></a:effectStyle></a:effectStyleLst><a:bgFillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:bgFillStyleLst></a:fmtScheme>
  </a:themeElements>
  <a:objectDefaults/>
</a:theme>''';
  return _utf8(xml);
}

List<int> _buildSlideMaster(String bg) {
  final xml = '''<?xml version="1.0" encoding="UTF-8"?>
<p:sldMaster xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:cSld>
    <p:bg>
      <p:bgPr>
        <a:solidFill><a:srgbClr val="$bg"/></a:solidFill>
        <a:effectLst/>
      </p:bgPr>
    </p:bg>
    <p:spTree>
      <p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>
      <p:grpSpPr/>
    </p:spTree>
  </p:cSld>
  <p:clrMap bg1="lt2" tx1="dk2" bg2="lt1" tx2="dk1" accent1="accent1" accent2="accent2" accent3="accent3" accent4="accent4" accent5="accent5" accent6="accent6" hlink="hlink" folHlink="folHlink"/>
  <p:sldLayoutIdLst>
    <p:sldLayoutId id="2147483649" r:id="rId1"/>
  </p:sldLayoutIdLst>
</p:sldMaster>''';
  return _utf8(xml);
}

List<int> _buildSlideMasterRels() {
  const xml = '''<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>
</Relationships>''';
  return _utf8(xml);
}

List<int> _buildSlideLayout() {
  const xml = '''<?xml version="1.0" encoding="UTF-8"?>
<p:sldLayout xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" type="blank" preserve="1">
  <p:cSld name="Blank">
    <p:spTree>
      <p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>
      <p:grpSpPr/>
    </p:spTree>
  </p:cSld>
</p:sldLayout>''';
  return _utf8(xml);
}

List<int> _buildSlideLayoutRels() {
  const xml = '''<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="../slideMasters/slideMaster1.xml"/>
</Relationships>''';
  return _utf8(xml);
}

