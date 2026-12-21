// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import 'doc_models.dart';

part 'office_docx.dart';
part 'office_odt.dart';
part 'office_pptx.dart';
part 'office_text.dart';
part 'office_write.dart';
part 'office_xlsx.dart';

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

  static String _xml(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');

  static Uint8List _zipOut(Archive a) =>
      Uint8List.fromList(ZipEncoder().encode(a));

  /// Builds a .docx from blocks (paragraph / heading / table / image).
  /// Implementation lives in office_write.dart.
  static Uint8List writeDocx(List<OfficeBlock> blocks,
          {String title = 'Document'}) =>
      _writeDocxImpl(blocks, title: title);

  /// Builds an .xlsx. [sheets]: sheet name → rows.
  /// Implementation lives in office_write.dart.
  static Uint8List writeXlsx(Map<String, List<List<String>>> sheets,
          {List<List<String>>? single}) =>
      _writeXlsxImpl(sheets, single: single);
}
