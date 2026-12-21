part of 'office_io.dart';

  OfficeDoc _odt(Uint8List bytes, String kind) {
    final z = OfficeIO._zip(bytes, kind);
    final f = OfficeIO._find(z, 'content.xml');
    if (f == null) {
      throw const DocException('This OpenDocument file has no content.xml.');
    }
    final doc = XmlDocument.parse(OfficeIO._text(f));
    final blocks = <OfficeBlock>[];
    final root = doc.rootElement;

    void imageOf(XmlElement frame) {
      for (final im in OfficeIO._kids(frame, 'image')) {
        final href = (OfficeIO._attr(im, 'href') ?? OfficeIO._attr(im, 'name') ?? '')
            .replaceFirst(RegExp(r'^\.\./'), '');
        final data = OfficeIO._bytes(OfficeIO._find(z, href));
        if (data.length > 100) {
          blocks.add(OfficeBlock(
            kind: BlockKind.image,
            image: data,
            imageExt:
                href.contains('.') ? href.split('.').last.toLowerCase() : 'png',
          ));
        }
      }
    }

    String odText(XmlElement p) {
      final sb = StringBuffer();
      for (final n in p.children) {
        if (n is XmlText) {
          sb.write(n.value);
        } else if (n is XmlElement) {
          switch (n.name.local) {
            case 's':
              sb.write(' ' * (int.tryParse(OfficeIO._attr(n, 'c') ?? '1') ?? 1));
            case 'tab':
              sb.write('\t');
            case 'line-break':
              sb.write('\n');
            case 'note':
              break; // footnotes: keep the body text clean
            default:
              sb.write(odText(n));
          }
        }
      }
      return sb.toString();
    }

    void tableOf(XmlElement tbl) {
      final table = <List<String>>[];
      for (final row in OfficeIO._kids(tbl, 'table-row')) {
        final cells = <String>[];
        for (final cell in OfficeIO._kids(row, 'table-cell')) {
          final text = OfficeIO._kids(cell, 'p').map(odText).join('\n').trim();
          final span =
              int.tryParse(OfficeIO._attr(cell, 'number-columns-repeated') ?? '1') ?? 1;
          for (var i = 0; i < span && i < 200; i++) {
            cells.add(text);
          }
        }
        while (cells.isNotEmpty && cells.last.isEmpty) {
          cells.removeLast();
        }
        table.add(cells);
      }
      while (table.isNotEmpty && table.last.isEmpty) {
        table.removeLast();
      }
      if (table.isNotEmpty) {
        blocks.add(OfficeBlock(
            kind: BlockKind.table,
            table: table,
            label: OfficeIO._attr(tbl, 'name') ?? ''));
      }
    }

    void walk(XmlElement el) {
      for (final c in el.children.whereType<XmlElement>()) {
        switch (c.name.local) {
          case 'h':
            final lvl = int.tryParse(OfficeIO._attr(c, 'outline-level') ?? '1') ?? 1;
            final t = odText(c).trim();
            if (t.isNotEmpty) {
              blocks.add(OfficeBlock(
                  kind: BlockKind.heading, text: t, level: lvl.clamp(1, 6)));
            }
          case 'p':
            final t = odText(c).trim();
            final parent = c.parent is XmlElement
                ? (c.parent as XmlElement).name.local
                : '';
            if (t.isNotEmpty) {
              blocks.add(OfficeBlock(
                  kind: parent == 'list-item'
                      ? BlockKind.listItem
                      : BlockKind.paragraph,
                  text: t));
            }
            for (final fr in OfficeIO._kids(c, 'frame')) {
              imageOf(fr);
            }
          case 'list':
            walk(c);
          case 'table':
            tableOf(c);
          case 'frame':
            imageOf(c);
          default:
            walk(c);
        }
      }
    }

    walk(root);
    return OfficeDoc(blocks, kind);
  }

  OfficeDoc _readOdt(Uint8List bytes) => _odt(bytes, 'odt');

  OfficeDoc _readOds(Uint8List bytes) {
    final z = OfficeIO._zip(bytes, 'ods');
    final f = OfficeIO._find(z, 'content.xml');
    if (f == null) {
      throw const DocException('This ODS file has no content.xml.');
    }
    final doc = XmlDocument.parse(OfficeIO._text(f));
    final blocks = <OfficeBlock>[];
    for (final tbl in OfficeIO._desc(doc, 'table')) {
      final table = <List<String>>[];
      for (final row in OfficeIO._kids(tbl, 'table-row')) {
        final cells = <String>[];
        for (final cell in OfficeIO._kids(row, 'table-cell')
            .followedBy(OfficeIO._kids(row, 'covered-table-cell'))) {
          final text =
              OfficeIO._kids(cell, 'p').map((p) => p.innerText).join('\n').trim();
          final span =
              int.tryParse(OfficeIO._attr(cell, 'number-columns-repeated') ?? '1') ?? 1;
          if (span > 200 && text.isEmpty) continue;
          for (var i = 0; i < span && i < 200; i++) {
            cells.add(text);
          }
        }
        while (cells.isNotEmpty && cells.last.isEmpty) {
          cells.removeLast();
        }
        table.add(cells);
      }
      while (table.isNotEmpty && table.last.isEmpty) {
        table.removeLast();
      }
      if (table.isNotEmpty) {
        blocks.add(OfficeBlock(
            kind: BlockKind.table,
            table: table,
            label: OfficeIO._attr(tbl, 'name') ?? ''));
      }
    }
    if (blocks.isEmpty) {
      throw const DocException('No data found in this ODS file.');
    }
    return OfficeDoc(blocks, 'ods');
  }

  OfficeDoc _readOdp(Uint8List bytes) {
    final z = OfficeIO._zip(bytes, 'odp');
    final f = OfficeIO._find(z, 'content.xml');
    if (f == null) {
      throw const DocException('This ODP file has no content.xml.');
    }
    final doc = XmlDocument.parse(OfficeIO._text(f));
    final blocks = <OfficeBlock>[];
    var page = 0;
    for (final pg in OfficeIO._desc(doc, 'page')) {
      if (page++ > 0) blocks.add(const OfficeBlock(kind: BlockKind.pageBreak));
      String? title;
      final body = <String>[];
      for (final fr in OfficeIO._kids(pg, 'frame')) {
        final cls = OfficeIO._attr(fr, 'class') ?? '';
        final text = OfficeIO._desc(fr, 'p').map((p) => p.innerText).join('\n').trim();
        if (cls == 'title') {
          title = text;
        } else if (text.isNotEmpty) {
          body.add(text);
        }
        for (final im in OfficeIO._kids(fr, 'image')) {
          final href =
              (OfficeIO._attr(im, 'href') ?? '').replaceFirst(RegExp(r'^\.\./'), '');
          final data = OfficeIO._bytes(OfficeIO._find(z, href));
          if (data.length > 100) {
            blocks.add(OfficeBlock(
              kind: BlockKind.image,
              image: data,
              imageExt: href.contains('.')
                  ? href.split('.').last.toLowerCase()
                  : 'png',
            ));
          }
        }
      }
      if (title != null && title.isNotEmpty) {
        blocks.add(OfficeBlock(kind: BlockKind.heading, text: title, level: 1));
      }
      for (final t in body) {
        blocks.add(OfficeBlock(kind: BlockKind.listItem, text: t));
      }
    }
    if (blocks.isEmpty) {
      throw const DocException('No slides found in this ODP file.');
    }
    return OfficeDoc(blocks, 'odp');
  }


