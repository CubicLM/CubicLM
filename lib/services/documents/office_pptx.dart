part of 'office_io.dart';

  OfficeDoc _readPptx(Uint8List bytes) {
    final z = OfficeIO._zip(bytes, 'pptx');
    final slides = <String>[];
    for (final f in z.files) {
      final m = RegExp(r'ppt/slides/slide(\d+)\.xml', caseSensitive: false)
          .firstMatch(f.name);
      if (m != null) slides.add(f.name);
    }
    slides.sort((a, b) {
      int n(String s) =>
          int.parse(RegExp(r'slide(\d+)\.xml', caseSensitive: false)
              .firstMatch(s)!
              .group(1)!);
      return n(a).compareTo(n(b));
    });
    if (slides.isEmpty) throw const DocException('This PPTX has no slides.');
    final blocks = <OfficeBlock>[];
    for (final path in slides) {
      if (blocks.isNotEmpty) {
        blocks.add(const OfficeBlock(kind: BlockKind.pageBreak));
      }
      final rels = OfficeIO._rels(z, path);
      final doc = XmlDocument.parse(OfficeIO._text(OfficeIO._find(z, path)));
      final slide = doc.rootElement;
      var title = '';
      String? titleOf(XmlElement sp) {
        for (final ph in OfficeIO._desc(sp, 'ph')) {
          final t = OfficeIO._attr(ph, 'type');
          if (t == 'title' || t == 'ctrTitle') return 'title';
        }
        return null;
      }

      // Text shapes in document order, tables kept as tables.
      final seenTables = <XmlElement>{};
      for (final tbl in OfficeIO._desc(slide, 'tbl')) {
        seenTables.add(tbl);
      }
      for (final sp in OfficeIO._desc(slide, 'sp')) {
        if (titleOf(sp) == 'title') {
          title = OfficeIO._desc(sp, 'p').map(OfficeIO._paraText).join(' ').trim();
        }
      }
      // Images on the slide.
      for (final pic in OfficeIO._desc(slide, 'pic')) {
        for (final b in OfficeIO._desc(pic, 'blip')) {
          final target = rels[OfficeIO._attr(b, 'embed') ?? ''];
          if (target == null) continue;
          final data = OfficeIO._bytes(OfficeIO._find(z, target));
          if (data.length > 100) {
            blocks.add(OfficeBlock(
              kind: BlockKind.image,
              image: data,
              imageExt: target.contains('.')
                  ? target.split('.').last.toLowerCase()
                  : 'png',
            ));
          }
        }
      }
      if (title.isNotEmpty) {
        blocks.add(OfficeBlock(kind: BlockKind.heading, text: title, level: 1));
      }
      final consumed = <XmlElement>{};
      for (final p in OfficeIO._desc(slide, 'p')) {
        XmlElement? inTable;
        for (XmlNode? a = p.parent; a != null; a = a.parent) {
          if (a is XmlElement && seenTables.contains(a)) {
            inTable = a;
            break;
          }
        }
        if (inTable != null) {
          if (!consumed.contains(inTable)) {
            consumed.add(inTable);
            final table = <List<String>>[];
            for (final tr in OfficeIO._kids(inTable, 'tr')) {
              final row = <String>[];
              for (final tc in OfficeIO._kids(tr, 'tc')) {
                row.add(OfficeIO._desc(tc, 'p').map(OfficeIO._paraText).join('\n').trim());
              }
              table.add(row);
            }
            blocks.add(OfficeBlock(kind: BlockKind.table, table: table));
          }
          continue;
        }
        final text = OfficeIO._paraText(p).trim();
        if (text.isEmpty || text == title) continue;
        final par = p.parent;
        blocks.add(OfficeBlock(
            kind: par is XmlElement &&
                    par.name.local == 'sp' &&
                    OfficeIO._desc(par, 'buChar').isNotEmpty
                ? BlockKind.listItem
                : BlockKind.paragraph,
            text: text));
      }
    }
    return OfficeDoc(blocks, 'pptx');
  }


