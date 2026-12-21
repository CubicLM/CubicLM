part of 'office_io.dart';

  /// Builds a .docx from blocks (paragraph / heading / table / image).
  Uint8List _writeDocxImpl(List<OfficeBlock> blocks,
      {String title = 'Document'}) {
    final a = Archive();
    const ct = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Default Extension="png" ContentType="image/png"/><Default Extension="jpeg" ContentType="image/jpeg"/><Default Extension="jpg" ContentType="image/jpeg"/><Default Extension="gif" ContentType="image/gif"/><Default Extension="bmp" ContentType="image/bmp"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/><Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/><Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/><Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/></Types>''';
    const rels = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/><Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/></Relationships>''';
    final styles = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:eastAsia="Calibri" w:cs="Calibri"/><w:sz w:val="22"/><w:szCs w:val="22"/></w:rPr></w:rPrDefault><w:pPrDefault><w:pPr><w:spacing w:after="120" w:line="276" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults><w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>'''
        '${[
      for (var i = 1; i <= 6; i++)
        '<w:style w:type="paragraph" w:styleId="Heading$i"><w:name w:val="heading $i"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:spacing w:before="${320 - i * 30}" w:after="80"/><w:outlineLvl w:val="${i - 1}"/></w:pPr><w:rPr><w:b/><w:sz w:val="${(36 - i * 2) * 2 ~/ 2}"/><w:szCs w:val="${(36 - i * 2) * 2 ~/ 2}"/></w:rPr></w:style>'
    ].join()}'
        '</w:styles>';
    const core = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"><dc:title>TITLE</dc:title><dc:creator>CubicDocuments</dc:creator></cp:coreProperties>''';
    const app = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties"><Application>CubicDocuments</Application></Properties>''';

    final body = StringBuffer();
    final docRels = StringBuffer();
    var mediaId = 10;
    var rid = 3;
    String para(String text, String style) {
      final runs = text
          .split('\n')
          .map((l) => '<w:r><w:t xml:space="preserve">${OfficeIO._xml(l)}</w:t></w:r>')
          .join('<w:r><w:br/></w:r>');
      return '<w:p><w:pPr>${style.isEmpty ? '' : '<w:pStyle w:val="$style"/>'}</w:pPr>$runs</w:p>';
    }

    for (final b in blocks) {
      switch (b.kind) {
        case BlockKind.heading:
          body.write(para(
              b.text, b.level >= 1 && b.level <= 6 ? 'Heading${b.level}' : ''));
        case BlockKind.paragraph:
        case BlockKind.listItem:
          body.write(para(b.text, ''));
        case BlockKind.pageBreak:
          body.write('<w:p><w:r><w:br w:type="page"/></w:r></w:p>');
        case BlockKind.image:
          final data = b.image;
          if (data == null) break;
          final ext = ['png', 'jpeg', 'jpg', 'gif', 'bmp'].contains(b.imageExt)
              ? b.imageExt
              : 'png';
          final id = 'rId${rid++}';
          final name = 'image${mediaId++}.$ext';
          a.addFile(ArchiveFile('word/media/$name', data.length, data));
          docRels.write(
              '<Relationship Id="$id" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/$name"/>');
          body.write(
              '<w:p><w:r><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0"><wp:extent cx="5274310" cy="3955732"/><wp:docPr id="$mediaId" name="Picture $mediaId"/><a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:nvPicPr><pic:cNvPr id="$mediaId" name="$name"/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip r:embed="$id"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill><pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="5274310" cy="3955732"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>');
        case BlockKind.table:
          if (b.table.isEmpty) break;
          final cols =
              b.table.map((r) => r.length).reduce((m, n) => n > m ? n : m);
          body.write(
              '<w:tbl><w:tblPr><w:tblStyle w:val="TableGrid"/><w:tblW w:w="0" w:type="auto"/><w:tblBorders>'
              '<w:top w:val="single" w:sz="4" w:space="0" w:color="999999"/><w:left w:val="single" w:sz="4" w:space="0" w:color="999999"/><w:bottom w:val="single" w:sz="4" w:space="0" w:color="999999"/><w:right w:val="single" w:sz="4" w:space="0" w:color="999999"/><w:insideH w:val="single" w:sz="4" w:space="0" w:color="BBBBBB"/><w:insideV w:val="single" w:sz="4" w:space="0" w:color="BBBBBB"/></w:tblBorders></w:tblPr><w:tblGrid>'
              '${List.filled(cols, '<w:gridCol w:w="${(9360 ~/ cols).clamp(400, 9360)}"/>').join()}'
              '</w:tblGrid>');
          b.table.asMap().forEach((ri, row) {
            body.write('<w:tr>');
            for (var c = 0; c < cols; c++) {
              final text = c < row.length ? row[c] : '';
              body.write(
                  '<w:tc><w:tcPr><w:tcW w:w="${(9360 ~/ cols).clamp(400, 9360)}" w:type="dxa"/></w:tcPr>'
                  '${text.split('\n').map((l) => '<w:p><w:r>${ri == 0 ? '<w:rPr><w:b/></w:rPr>' : ''}<w:t xml:space="preserve">${OfficeIO._xml(l)}</w:t></w:r></w:p>').join()}'
                  '</w:tc>');
            }
            body.write('</w:tr>');
          });
          body.write('</w:tbl>');
      }
    }
    final document = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"><w:body>$body<sw:sectPr xmlns:sw="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><sw:pgSz sw:w="11906" sw:h="16838"/><sw:pgMar sw:top="1134" sw:right="1134" sw:bottom="1134" sw:left="1134"/></sw:sectPr></w:body></w:document>''';
    final documentRels =
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>$docRels</Relationships>''';
    a.addFile(ArchiveFile('[Content_Types].xml', ct.length, utf8.encode(ct)));
    a.addFile(ArchiveFile('_rels/.rels', rels.length, utf8.encode(rels)));
    a.addFile(
        ArchiveFile('word/styles.xml', styles.length, utf8.encode(styles)));
    a.addFile(ArchiveFile(
        'word/document.xml', document.length, utf8.encode(document)));
    a.addFile(ArchiveFile('word/_rels/document.xml.rels', documentRels.length,
        utf8.encode(documentRels)));
    a.addFile(ArchiveFile('docProps/core.xml', core.length,
        utf8.encode(core.replaceAll('TITLE', OfficeIO._xml(title)))));
    a.addFile(ArchiveFile('docProps/app.xml', app.length, utf8.encode(app)));
    return OfficeIO._zipOut(a);
  }

  /// Builds an .xlsx. [sheets]: sheet name → rows.
  Uint8List _writeXlsxImpl(Map<String, List<List<String>>> sheets,
      {List<List<String>>? single}) {
    final a = Archive();
    final names = sheets.isNotEmpty
        ? sheets.keys.toList()
        : (single == null ? <String>[] : ['Sheet1']);
    final data = sheets.isNotEmpty ? sheets.values.toList() : [single ?? []];
    final ct =
        StringBuffer('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>''');
    for (var i = 1; i <= names.length; i++) {
      ct.write(
          '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>');
    }
    ct.write('</Types>');
    final wb =
        StringBuffer('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>''');
    final wbRels =
        StringBuffer('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">''');
    for (var i = 0; i < names.length; i++) {
      wb.write(
          '<sheet name="${OfficeIO._xml(names[i].replaceAll(RegExp(r'[\\[\\]:*?/\\\\]'), ' '))}" sheetId="${i + 1}" r:id="rId${i + 1}"/>');
      wbRels.write(
          '<Relationship Id="rId${i + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet${i + 1}.xml"/>');
    }
    wb.write('</sheets></workbook>');
    wbRels.write('</Relationships>');
    for (var i = 0; i < data.length; i++) {
      final rows = data[i];
      final sheet = StringBuffer(
          '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>''');
      for (var r = 0; r < rows.length; r++) {
        sheet.write('<row r="${r + 1}">');
        for (var c = 0; c < rows[r].length; c++) {
          final raw = rows[r][c];
          if (raw.isEmpty) continue;
          final ref = '${_colName(c)}${r + 1}';
          final n = num.tryParse(raw);
          if (n != null && raw.length < 40 && !raw.startsWith('0')) {
            sheet.write('<c r="$ref"><v>$raw</v></c>');
          } else {
            sheet.write(
                '<c r="$ref" t="inlineStr"><is><t xml:space="preserve">${OfficeIO._xml(raw)}</t></is></c>');
          }
        }
        sheet.write('</row>');
      }
      sheet.write('</sheetData></worksheet>');
      final s = sheet.toString();
      a.addFile(ArchiveFile(
          'xl/worksheets/sheet${i + 1}.xml', s.length, utf8.encode(s)));
    }
    const rels = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>''';
    final wbs = wb.toString();
    final wbrs = wbRels.toString();
    final cts = ct.toString();
    a.addFile(ArchiveFile('[Content_Types].xml', cts.length, utf8.encode(cts)));
    a.addFile(ArchiveFile('_rels/.rels', rels.length, utf8.encode(rels)));
    a.addFile(ArchiveFile('xl/workbook.xml', wbs.length, utf8.encode(wbs)));
    a.addFile(ArchiveFile(
        'xl/_rels/workbook.xml.rels', wbrs.length, utf8.encode(wbrs)));
    return OfficeIO._zipOut(a);
  }

  String _colName(int i) {
    var s = '';
    var n = i + 1;
    while (n > 0) {
      final r = (n - 1) % 26;
      s = String.fromCharCode(0x41 + r) + s;
      n = (n - 1) ~/ 26;
    }
    return s;
  }
