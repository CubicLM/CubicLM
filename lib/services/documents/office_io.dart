// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import 'doc_models.dart';

enum BlockKind { heading, paragraph, listItem, table, image, pageBreak }

class OfficeBlock {
  final BlockKind kind;
  final String text;
  final int level; // heading level 1..6
  final List<List<String>> table;
  final Uint8List? image;
  final String imageExt;
  final String label; // sheet name / caption

  const OfficeBlock({
    required this.kind,
    this.text = '',
    this.level = 1,
    this.table = const [],
    this.image,
    this.imageExt = 'png',
    this.label = '',
  });
}

class OfficeDoc {
  final List<OfficeBlock> blocks;
  final String sourceFormat;
  const OfficeDoc(this.blocks, this.sourceFormat);

  String toPlainText() {
    final sb = StringBuffer();
    for (final b in blocks) {
      switch (b.kind) {
        case BlockKind.pageBreak:
          sb.write('\n\n');
        case BlockKind.image:
          break;
        case BlockKind.table:
          if (b.label.isNotEmpty) sb.writeln('## ${b.label}');
          for (final row in b.table) {
            sb.writeln(row.join('\t'));
          }
          sb.writeln();
        case _:
          sb.writeln(b.text);
      }
    }
    return sb.toString().trim();
  }
}

/// Reads and writes DOCX / XLSX / PPTX / ODT / ODS / ODP without any
/// native dependency — straight ZIP + XML.
class OfficeIO {
  OfficeIO._();

  // ── reading ─────────────────────────────────────────────────────

  static Future<OfficeDoc> read(DocFile file) async {
    final ext = file.ext;
    final modern = {'doc': 'docx', 'xls': 'xlsx', 'ppt': 'pptx'}[ext] ?? ext;
    final unsupported =
        'Legacy binary .$ext files are not supported. Open the file in Word / Excel / PowerPoint and save it as .$modern (DOCX / XLSX / PPTX).';
    if (ext == 'doc' || ext == 'xls' || ext == 'ppt') {
      // Many ".doc" files are really something else — sniff the bytes.
      final head = String.fromCharCodes(file.bytes.take(64));
      if (head.startsWith('PK')) {
        return read(DocFile(name: '${file.stem}.${ext}x', bytes: file.bytes));
      }
      if (head.contains(r'{\rtf') || head.contains(r'{\pntext')) {
        return OfficeDoc(
            _readRtf(utf8.decode(file.bytes, allowMalformed: true)), 'rtf');
      }
      final lower = head.toLowerCase();
      if (lower.contains('<html') ||
          lower.contains('<!doctype') ||
          lower.contains('<?xml') ||
          lower.contains('<o:')) {
        return OfficeDoc(
            _readHtml(utf8.decode(file.bytes, allowMalformed: true)), 'html');
      }
      throw DocException(unsupported);
    }
    switch (ext) {
      case 'docx':
        return _readDocx(file.bytes);
      case 'pptx':
        return _readPptx(file.bytes);
      case 'xlsx':
        return _readXlsx(file.bytes);
      case 'xlsm':
        return _readXlsx(file.bytes);
      case 'odt':
        return _readOdt(file.bytes);
      case 'ods':
        return _readOds(file.bytes);
      case 'odp':
        return _readOdp(file.bytes);
      case 'rtf':
        return OfficeDoc(
            _readRtf(utf8.decode(file.bytes, allowMalformed: true)), 'rtf');
      case 'csv':
        return OfficeDoc(
            _readCsv(utf8.decode(file.bytes, allowMalformed: true)), 'csv');
      case 'html':
      case 'htm':
        return OfficeDoc(
            _readHtml(utf8.decode(file.bytes, allowMalformed: true)), 'html');
      default:
        throw DocException('.$ext files are not supported here.');
    }
  }

  static Archive _zip(Uint8List bytes, String what) {
    if (bytes.isEmpty || bytes[0] != 0x50 || bytes[1] != 0x4b) {
      throw DocException(
          'This .$what file is damaged or is not a real Office file.');
    }
    try {
      return ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw DocException('This .$what file could not be opened.');
    }
  }

  static ArchiveFile? _find(Archive z, String path) {
    final lower = path.toLowerCase();
    for (final f in z.files) {
      final n = f.name.toLowerCase();
      if (n == lower || n.endsWith('/$lower') || n == lower.substring(1)) {
        return f;
      }
    }
    return null;
  }

  static Uint8List _bytes(ArchiveFile? f) =>
      f == null ? Uint8List(0) : Uint8List.fromList(f.content as List<int>);

  static String _text(ArchiveFile? f) =>
      utf8.decode(_bytes(f), allowMalformed: true);

  static Iterable<XmlElement> _kids(XmlNode e, String local) =>
      e.children.whereType<XmlElement>().where((c) => c.name.local == local);

  static Iterable<XmlElement> _desc(XmlNode e, String local) =>
      e.descendants.whereType<XmlElement>().where((c) => c.name.local == local);

  static String? _attr(XmlElement e, String local) {
    for (final a in e.attributes) {
      if (a.name.local == local) return a.value;
    }
    return null;
  }

  static XmlElement? _first(XmlDocument d, String local) {
    for (final n in d.descendants) {
      if (n is XmlElement && n.name.local == local) return n;
    }
    return null;
  }

  /// Relationship id → archive path for the rels file of [ownerPath].
  static Map<String, String> _rels(Archive z, String ownerPath) {
    final slash = ownerPath.lastIndexOf('/');
    final dir = slash < 0 ? '' : ownerPath.substring(0, slash + 1);
    final base = ownerPath.substring(slash + 1);
    final relsPath = '${dir}_rels/$base.rels';
    final out = <String, String>{};
    final f = _find(z, relsPath);
    if (f == null) return out;
    try {
      final doc = XmlDocument.parse(_text(f));
      for (final r in doc.descendants) {
        if (r is! XmlElement || r.name.local != 'Relationship') continue;
        final id = _attr(r, 'Id');
        var target = _attr(r, 'Target') ?? '';
        if (id == null || target.isEmpty) continue;
        if (target.startsWith('/')) {
          target = target.substring(1);
        } else {
          target = dir + target;
        }
        out[id] = target;
      }
    } catch (_) {}
    return out;
  }

  static String _paraText(XmlElement p) {
    final sb = StringBuffer();
    for (final n in p.descendants) {
      if (n is! XmlElement) continue;
      switch (n.name.local) {
        case 't':
          sb.write(n.innerText);
        case 'tab':
          sb.write('\t');
        case 'br':
        case 'cr':
          sb.write('\n');
        case 'noBreakHyphen':
          sb.write('-');
      }
    }
    return sb.toString();
  }

  static OfficeDoc _readDocx(Uint8List bytes) {
    final z = _zip(bytes, 'docx');
    final docXml = _find(z, 'word/document.xml');
    if (docXml == null) {
      throw const DocException('This DOCX has no document body.');
    }
    final rels = _rels(z, 'word/document.xml');
    final doc = XmlDocument.parse(_text(docXml));
    final body = _first(doc, 'body');
    final blocks = <OfficeBlock>[];
    if (body == null) return OfficeDoc(blocks, 'docx');
    for (final child in body.children.whereType<XmlElement>()) {
      switch (child.name.local) {
        case 'p':
          final text = _paraText(child).trim();
          final img = _inlineImage(z, child, rels);
          if (img != null) blocks.add(img);
          if (text.isEmpty) continue;
          final style = _paraStyle(child);
          final isList = _desc(child, 'numPr').isNotEmpty;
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
          for (final tr in _kids(child, 'tr')) {
            final row = <String>[];
            for (final tc in _kids(tr, 'tc')) {
              row.add(_kids(tc, 'p').map(_paraText).join('\n').trim());
            }
            table.add(row);
          }
          if (table.isNotEmpty) {
            blocks.add(OfficeBlock(kind: BlockKind.table, table: table));
          }
        case 'sdt':
          // Structured content (TOC, cover pages): flatten its paragraphs.
          for (final p in _desc(child, 'p')) {
            final text = _paraText(p).trim();
            if (text.isNotEmpty) {
              blocks.add(OfficeBlock(kind: BlockKind.paragraph, text: text));
            }
          }
      }
    }
    return OfficeDoc(blocks, 'docx');
  }

  static String _paraStyle(XmlElement p) {
    for (final pr in _kids(p, 'pPr')) {
      for (final st in _kids(pr, 'pStyle')) {
        final v = _attr(st, 'val');
        if (v != null) return v;
      }
    }
    return '';
  }

  static OfficeBlock? _inlineImage(
      Archive z, XmlElement p, Map<String, String> rels) {
    try {
      for (final b in _desc(p, 'blip')) {
        final id = _attr(b, 'embed') ?? _attr(b, 'link');
        final target = id == null ? null : rels[id];
        if (target == null) continue;
        final data = _bytes(_find(z, target));
        if (data.length < 100) continue;
        return OfficeBlock(
          kind: BlockKind.image,
          image: data,
          imageExt: target.contains('.')
              ? target.split('.').last.toLowerCase()
              : 'png',
        );
      }
      for (final b in _desc(p, 'imagedata')) {
        final id = _attr(b, 'id') ?? _attr(b, 'href');
        final target = id == null ? null : rels[id];
        if (target == null) continue;
        final data = _bytes(_find(z, target));
        if (data.length < 100) continue;
        return OfficeBlock(
          kind: BlockKind.image,
          image: data,
          imageExt: target.contains('.')
              ? target.split('.').last.toLowerCase()
              : 'png',
        );
      }
    } catch (_) {}
    return null;
  }

  static OfficeDoc _readPptx(Uint8List bytes) {
    final z = _zip(bytes, 'pptx');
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
      final rels = _rels(z, path);
      final doc = XmlDocument.parse(_text(_find(z, path)));
      final slide = doc.rootElement;
      var title = '';
      String? titleOf(XmlElement sp) {
        for (final ph in _desc(sp, 'ph')) {
          final t = _attr(ph, 'type');
          if (t == 'title' || t == 'ctrTitle') return 'title';
        }
        return null;
      }

      // Text shapes in document order, tables kept as tables.
      final seenTables = <XmlElement>{};
      for (final tbl in _desc(slide, 'tbl')) {
        seenTables.add(tbl);
      }
      for (final sp in _desc(slide, 'sp')) {
        if (titleOf(sp) == 'title') {
          title = _desc(sp, 'p').map(_paraText).join(' ').trim();
        }
      }
      // Images on the slide.
      for (final pic in _desc(slide, 'pic')) {
        for (final b in _desc(pic, 'blip')) {
          final target = rels[_attr(b, 'embed') ?? ''];
          if (target == null) continue;
          final data = _bytes(_find(z, target));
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
      for (final p in _desc(slide, 'p')) {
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
            for (final tr in _kids(inTable, 'tr')) {
              final row = <String>[];
              for (final tc in _kids(tr, 'tc')) {
                row.add(_desc(tc, 'p').map(_paraText).join('\n').trim());
              }
              table.add(row);
            }
            blocks.add(OfficeBlock(kind: BlockKind.table, table: table));
          }
          continue;
        }
        final text = _paraText(p).trim();
        if (text.isEmpty || text == title) continue;
        final par = p.parent;
        blocks.add(OfficeBlock(
            kind: par is XmlElement &&
                    par.name.local == 'sp' &&
                    _desc(par, 'buChar').isNotEmpty
                ? BlockKind.listItem
                : BlockKind.paragraph,
            text: text));
      }
    }
    return OfficeDoc(blocks, 'pptx');
  }

  static OfficeDoc _readXlsx(Uint8List bytes) {
    final z = _zip(bytes, 'xlsx');
    final wbXml = _find(z, 'xl/workbook.xml');
    if (wbXml == null) throw const DocException('This XLSX has no workbook.');
    final rels = _rels(z, 'xl/workbook.xml');
    final shared = <String>[];
    final ss = _find(z, 'xl/sharedStrings.xml');
    if (ss != null) {
      final doc = XmlDocument.parse(_text(ss));
      for (final si in doc.descendants) {
        if (si is XmlElement && si.name.local == 'si') {
          shared.add(si.descendants
              .whereType<XmlElement>()
              .where((t) => t.name.local == 't')
              .map((t) => t.innerText)
              .join());
        }
      }
    }
    final blocks = <OfficeBlock>[];
    final wb = XmlDocument.parse(_text(wbXml));
    for (final sh in _desc(wb, 'sheet')) {
      final name = _attr(sh, 'name') ?? 'Sheet${blocks.length + 1}';
      final target = rels[_attr(sh, 'id') ?? ''];
      final f = target == null ? null : _find(z, target);
      if (f == null) continue;
      final table = _readSheet(XmlDocument.parse(_text(f)), shared);
      if (table.isEmpty) continue;
      blocks.add(OfficeBlock(kind: BlockKind.table, table: table, label: name));
    }
    if (blocks.isEmpty) throw const DocException('No data found in this XLSX.');
    return OfficeDoc(blocks, 'xlsx');
  }

  static int _colIndex(String ref) {
    final letters =
        RegExp(r'^[A-Z]+').firstMatch(ref.toUpperCase())?.group(0) ?? '';
    var n = 0;
    for (final c in letters.codeUnits) {
      n = n * 26 + (c - 0x40);
    }
    return n - 1;
  }

  static List<List<String>> _readSheet(XmlDocument doc, List<String> shared) {
    final rows = <int, Map<int, String>>{};
    for (final c in _desc(doc, 'c')) {
      final ref = _attr(c, 'r') ?? '';
      final m = RegExp(r'(\d+)').firstMatch(ref);
      if (m == null) continue;
      final r = int.parse(m.group(1)!) - 1;
      final col = _colIndex(ref);
      final type = _attr(c, 'type') ?? _attr(c, 't');
      String? value;
      if (type == 'inlineStr') {
        value = _desc(c, 't').map((t) => t.innerText).join();
      } else {
        final v = _kids(c, 'v').isEmpty ? null : _kids(c, 'v').first.innerText;
        if (v != null) {
          if (type == 's') {
            final i = int.tryParse(v);
            value = i != null && i < shared.length ? shared[i] : '';
          } else if (type == 'b') {
            value = v == '1' ? 'TRUE' : 'FALSE';
          } else {
            value = v;
          }
        }
      }
      if (value == null || value.isEmpty) continue;
      (rows[r] ??= <int, String>{})[col] = value;
    }
    if (rows.isEmpty) return [];
    final maxR = rows.keys.reduce((a, b) => a > b ? a : b);
    final maxC =
        rows.values.expand((m) => m.keys).reduce((a, b) => a > b ? a : b);
    if (maxR > 5000) rows.removeWhere((k, v) => k > 5000 && v.isEmpty);
    final out = <List<String>>[];
    for (var r = 0; r <= maxR && r <= 5000; r++) {
      final row = rows[r];
      if (row == null) continue;
      out.add([for (var c = 0; c <= maxC; c++) row[c] ?? '']);
    }
    return out;
  }

  // ── OpenDocument ─────────────────────────────────────────────────

  static OfficeDoc _odt(Uint8List bytes, String kind) {
    final z = _zip(bytes, kind);
    final f = _find(z, 'content.xml');
    if (f == null) {
      throw const DocException('This OpenDocument file has no content.xml.');
    }
    final doc = XmlDocument.parse(_text(f));
    final blocks = <OfficeBlock>[];
    final root = doc.rootElement;

    void imageOf(XmlElement frame) {
      for (final im in _kids(frame, 'image')) {
        final href = (_attr(im, 'href') ?? _attr(im, 'name') ?? '')
            .replaceFirst(RegExp(r'^\.\./'), '');
        final data = _bytes(_find(z, href));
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
              sb.write(' ' * (int.tryParse(_attr(n, 'c') ?? '1') ?? 1));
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
      for (final row in _kids(tbl, 'table-row')) {
        final cells = <String>[];
        for (final cell in _kids(row, 'table-cell')) {
          final text = _kids(cell, 'p').map(odText).join('\n').trim();
          final span =
              int.tryParse(_attr(cell, 'number-columns-repeated') ?? '1') ?? 1;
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
            label: _attr(tbl, 'name') ?? ''));
      }
    }

    void walk(XmlElement el) {
      for (final c in el.children.whereType<XmlElement>()) {
        switch (c.name.local) {
          case 'h':
            final lvl = int.tryParse(_attr(c, 'outline-level') ?? '1') ?? 1;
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
            for (final fr in _kids(c, 'frame')) {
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

  static OfficeDoc _readOdt(Uint8List bytes) => _odt(bytes, 'odt');

  static OfficeDoc _readOds(Uint8List bytes) {
    final z = _zip(bytes, 'ods');
    final f = _find(z, 'content.xml');
    if (f == null) {
      throw const DocException('This ODS file has no content.xml.');
    }
    final doc = XmlDocument.parse(_text(f));
    final blocks = <OfficeBlock>[];
    for (final tbl in _desc(doc, 'table')) {
      final table = <List<String>>[];
      for (final row in _kids(tbl, 'table-row')) {
        final cells = <String>[];
        for (final cell in _kids(row, 'table-cell')
            .followedBy(_kids(row, 'covered-table-cell'))) {
          final text =
              _kids(cell, 'p').map((p) => p.innerText).join('\n').trim();
          final span =
              int.tryParse(_attr(cell, 'number-columns-repeated') ?? '1') ?? 1;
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
            label: _attr(tbl, 'name') ?? ''));
      }
    }
    if (blocks.isEmpty) {
      throw const DocException('No data found in this ODS file.');
    }
    return OfficeDoc(blocks, 'ods');
  }

  static OfficeDoc _readOdp(Uint8List bytes) {
    final z = _zip(bytes, 'odp');
    final f = _find(z, 'content.xml');
    if (f == null) {
      throw const DocException('This ODP file has no content.xml.');
    }
    final doc = XmlDocument.parse(_text(f));
    final blocks = <OfficeBlock>[];
    var page = 0;
    for (final pg in _desc(doc, 'page')) {
      if (page++ > 0) blocks.add(const OfficeBlock(kind: BlockKind.pageBreak));
      String? title;
      final body = <String>[];
      for (final fr in _kids(pg, 'frame')) {
        final cls = _attr(fr, 'class') ?? '';
        final text = _desc(fr, 'p').map((p) => p.innerText).join('\n').trim();
        if (cls == 'title') {
          title = text;
        } else if (text.isNotEmpty) {
          body.add(text);
        }
        for (final im in _kids(fr, 'image')) {
          final href =
              (_attr(im, 'href') ?? '').replaceFirst(RegExp(r'^\.\./'), '');
          final data = _bytes(_find(z, href));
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

  static List<OfficeBlock> _readCsv(String src) {
    final rows = <List<String>>[];
    for (final line in src.split(RegExp(r'\r?\n'))) {
      if (line.trim().isEmpty) continue;
      final cells = <String>[];
      final sb = StringBuffer();
      var quoted = false;
      for (var i = 0; i < line.length; i++) {
        final c = line[i];
        if (c == '"') {
          if (quoted && i + 1 < line.length && line[i + 1] == '"') {
            sb.write('"');
            i++;
          } else {
            quoted = !quoted;
          }
        } else if (c == ',' && !quoted) {
          cells.add(sb.toString().trim());
          sb.clear();
        } else {
          sb.write(c);
        }
      }
      cells.add(sb.toString().trim());
      rows.add(cells);
    }
    if (rows.isEmpty) throw const DocException('This CSV is empty.');
    return [OfficeBlock(kind: BlockKind.table, table: rows, label: 'CSV')];
  }

  // ── RTF / HTML (for mislabelled ".doc" files) ───────────────────

  static List<OfficeBlock> _readRtf(String src) {
    var s = src;
    // Drop destination groups we never need.
    for (final head in [
      r'{\fonttbl',
      r'{\colortbl',
      r'{\stylesheet',
      r'{\info',
      r'{\pict',
      r'{\themedata',
      r'{\datastore',
      r'{\listtable',
      r'{\listoverridetable',
      r'{\rsidtbl',
      r'{\generator',
    ]) {
      var i = s.indexOf(head);
      while (i >= 0) {
        final end = _matchingBrace(s, i);
        if (end < 0) break;
        s = s.substring(0, i) + s.substring(end + 1);
        i = s.indexOf(head);
      }
    }
    final sb = StringBuffer();
    var i = 0;
    var skipGroup = false;
    var depth = 0;
    while (i < s.length) {
      final c = s[i];
      if (c == '{') {
        depth++;
        skipGroup = i + 1 < s.length &&
            s[i + 1] == '\\' &&
            i + 2 < s.length &&
            s[i + 2] == '*';
        i++;
        continue;
      }
      if (c == '}') {
        depth--;
        if (depth == 0) skipGroup = false;
        i++;
        continue;
      }
      if (c == '\\') {
        final m = RegExp(r"\\([a-zA-Z]+)(-?\d+)? ?|\\'([0-9a-fA-F]{2})|\\(.)")
            .matchAsPrefix(s, i);
        if (m == null) {
          i++;
          continue;
        }
        final word = m.group(1);
        if (m.group(3) != null) {
          if (!skipGroup) sb.writeCharCode(int.parse(m.group(3)!, radix: 16));
        } else if (word != null) {
          if (!skipGroup) {
            if (word == 'par' ||
                word == 'line' ||
                word == 'sect' ||
                word == 'page') {
              sb.write('\n');
            } else if (word == 'tab') {
              sb.write('\t');
            } else if (word == 'u' && m.group(2) != null) {
              final v = int.tryParse(m.group(2)!);
              if (v != null) {
                sb.writeCharCode(v < 0 ? v + 65536 : v);
                // Skip the fallback character after \uN.
                final after = s.substring(m.end);
                if (after.startsWith("'??") ||
                    RegExp(r"^'[0-9a-fA-F]{2}").hasMatch(after)) {
                  i = m.end + 3;
                  continue;
                } else if (after.startsWith('?')) {
                  i = m.end + 1;
                  continue;
                }
              }
            } else if (word == 'emdash') {
              sb.write('\u2014');
            } else if (word == 'endash') {
              sb.write('\u2013');
            } else if (word == 'lquote') {
              sb.write('\u2018');
            } else if (word == 'rquote') {
              sb.write('\u2019');
            } else if (word == 'ldblquote') {
              sb.write('\u201C');
            } else if (word == 'rdblquote') {
              sb.write('\u201D');
            } else if (word == 'bullet') {
              sb.write('\u2022');
            }
          }
        } else if (m.group(4) != null) {
          if (!skipGroup) sb.write(m.group(4));
        }
        i = m.end;
        continue;
      }
      if (c == '\r' || c == '\n') {
        i++;
        continue;
      }
      if (!skipGroup) sb.write(c);
      i++;
    }
    final blocks = <OfficeBlock>[];
    for (final line in sb.toString().split('\n')) {
      final t = line.trim();
      if (t.isNotEmpty) {
        blocks.add(OfficeBlock(kind: BlockKind.paragraph, text: t));
      }
    }
    if (blocks.isEmpty) {
      throw const DocException('No readable text found in this file.');
    }
    return blocks;
  }

  static int _matchingBrace(String s, int open) {
    var depth = 0;
    for (var i = open; i < s.length; i++) {
      final c = s[i];
      if (c == '\\') {
        i++;
        continue;
      }
      if (c == '{') {
        depth++;
      } else if (c == '}') {
        depth--;
        if (depth == 0) return i;
      }
    }
    return -1;
  }

  static List<OfficeBlock> _readHtml(String src) {
    var s = src;
    s = s.replaceAll(
        RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), '');
    s = s.replaceAll(
        RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), '');
    s = s.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
    s = s.replaceAll(RegExp(r'<(h[1-6])[^>]*>', caseSensitive: false), '\n@H@');
    s = s.replaceAll(
        RegExp(r'</(p|div|tr|li|h[1-6]|table|br)[^>]*>', caseSensitive: false),
        '\n');
    s = s.replaceAll(RegExp(r'</t[dh][^>]*>', caseSensitive: false), '\t');
    s = s.replaceAll(RegExp(r'<[^>]+>'), '');
    s = s
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&amp;', '&');
    final blocks = <OfficeBlock>[];
    for (var line in s.split('\n')) {
      final isHeading = line.startsWith('@H@');
      var t = line.replaceAll('@H@', '').trim();
      t = t.replaceAll(RegExp(r'[\t ]+$'), '');
      if (t.isEmpty) continue;
      blocks.add(OfficeBlock(
          kind: isHeading ? BlockKind.heading : BlockKind.paragraph,
          text: t,
          level: 1));
    }
    if (blocks.isEmpty) {
      throw const DocException('No readable text found in this file.');
    }
    return blocks;
  }

  // ── writing ─────────────────────────────────────────────────────

  static String _xml(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');

  static Uint8List _zipOut(Archive a) =>
      Uint8List.fromList(ZipEncoder().encode(a));

  /// Builds a .docx from blocks (paragraph / heading / table / image).
  static Uint8List writeDocx(List<OfficeBlock> blocks,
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
          .map((l) => '<w:r><w:t xml:space="preserve">${_xml(l)}</w:t></w:r>')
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
                  '${text.split('\n').map((l) => '<w:p><w:r>${ri == 0 ? '<w:rPr><w:b/></w:rPr>' : ''}<w:t xml:space="preserve">${_xml(l)}</w:t></w:r></w:p>').join()}'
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
        utf8.encode(core.replaceAll('TITLE', _xml(title)))));
    a.addFile(ArchiveFile('docProps/app.xml', app.length, utf8.encode(app)));
    return _zipOut(a);
  }

  /// Builds an .xlsx. [sheets]: sheet name → rows.
  static Uint8List writeXlsx(Map<String, List<List<String>>> sheets,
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
          '<sheet name="${_xml(names[i].replaceAll(RegExp(r'[\\[\\]:*?/\\\\]'), ' '))}" sheetId="${i + 1}" r:id="rId${i + 1}"/>');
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
                '<c r="$ref" t="inlineStr"><is><t xml:space="preserve">${_xml(raw)}</t></is></c>');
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
    return _zipOut(a);
  }

  static String _colName(int i) {
    var s = '';
    var n = i + 1;
    while (n > 0) {
      final r = (n - 1) % 26;
      s = String.fromCharCode(0x41 + r) + s;
      n = (n - 1) ~/ 26;
    }
    return s;
  }
}
