part of 'office_io.dart';

  OfficeDoc _readDocx(Uint8List bytes) {
    final z = OfficeIO._zip(bytes, 'docx');
    final docXml = OfficeIO._find(z, 'word/document.xml');
    if (docXml == null) {
      throw const DocException('This DOCX has no document body.');
    }
    final rels = OfficeIO._rels(z, 'word/document.xml');
    final doc = XmlDocument.parse(OfficeIO._text(docXml));
    final body = OfficeIO._first(doc, 'body');
    final blocks = <OfficeBlock>[];
    if (body == null) return OfficeDoc(blocks, 'docx');
    for (final child in body.children.whereType<XmlElement>()) {
      switch (child.name.local) {
        case 'p':
          final text = OfficeIO._paraText(child).trim();
          final img = OfficeIO._inlineImage(z, child, rels);
          if (img != null) blocks.add(img);
          if (text.isEmpty) continue;
          final style = _paraStyle(child);
          final isList = OfficeIO._desc(child, 'numPr').isNotEmpty;
          if (style.startsWith('Heading') || style == 'Title') {
            var lvl = 1;
            final m = RegExp(r'(\d)').firstMatch(style);
            if (m != null) lvl = int.tryParse(m.group(1)!) ?? 1;
            if (style == 'Title') lvl = 0;
            blocks.add(OfficeBlock(
                kind: BlockKind.heading, text: text, level: lvl.clamp(0, 6)));
          } else if (isList) {
            blocks.add(OfficeBlock(kind: BlockKind.listItem, text: text));
          } else {
            blocks.add(OfficeBlock(kind: BlockKind.paragraph, text: text));
          }
        case 'tbl':
          final table = <List<String>>[];
          for (final tr in OfficeIO._kids(child, 'tr')) {
            final row = <String>[];
            for (final tc in OfficeIO._kids(tr, 'tc')) {
              row.add(OfficeIO._kids(tc, 'p').map(OfficeIO._paraText).join('\n').trim());
            }
            table.add(row);
          }
          if (table.isNotEmpty) {
            blocks.add(OfficeBlock(kind: BlockKind.table, table: table));
          }
        case 'sdt':
          // Structured content (TOC, cover pages): flatten its paragraphs.
          for (final p in OfficeIO._desc(child, 'p')) {
            final text = OfficeIO._paraText(p).trim();
            if (text.isNotEmpty) {
              blocks.add(OfficeBlock(kind: BlockKind.paragraph, text: text));
            }
          }
      }
    }
    return OfficeDoc(blocks, 'docx');
  }

  String _paraStyle(XmlElement p) {
    for (final pr in OfficeIO._kids(p, 'pPr')) {
      for (final st in OfficeIO._kids(pr, 'pStyle')) {
        final v = OfficeIO._attr(st, 'val');
        if (v != null) return v;
      }
    }
    return '';
  }


