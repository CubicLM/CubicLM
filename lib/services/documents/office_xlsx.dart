part of 'office_io.dart';

  OfficeDoc _readXlsx(Uint8List bytes) {
    final z = OfficeIO._zip(bytes, 'xlsx');
    final wbXml = OfficeIO._find(z, 'xl/workbook.xml');
    if (wbXml == null) throw const DocException('This XLSX has no workbook.');
    final rels = OfficeIO._rels(z, 'xl/workbook.xml');
    final shared = <String>[];
    final ss = OfficeIO._find(z, 'xl/sharedStrings.xml');
    if (ss != null) {
      final doc = XmlDocument.parse(OfficeIO._text(ss));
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
    final wb = XmlDocument.parse(OfficeIO._text(wbXml));
    for (final sh in OfficeIO._desc(wb, 'sheet')) {
      final name = OfficeIO._attr(sh, 'name') ?? 'Sheet${blocks.length + 1}';
      final target = rels[OfficeIO._attr(sh, 'id') ?? ''];
      final f = target == null ? null : OfficeIO._find(z, target);
      if (f == null) continue;
      final table = _readSheet(XmlDocument.parse(OfficeIO._text(f)), shared);
      if (table.isEmpty) continue;
      blocks.add(OfficeBlock(kind: BlockKind.table, table: table, label: name));
    }
    if (blocks.isEmpty) throw const DocException('No data found in this XLSX.');
    return OfficeDoc(blocks, 'xlsx');
  }

  int _colIndex(String ref) {
    final letters =
        RegExp(r'^[A-Z]+').firstMatch(ref.toUpperCase())?.group(0) ?? '';
    var n = 0;
    for (final c in letters.codeUnits) {
      n = n * 26 + (c - 0x40);
    }
    return n - 1;
  }

  List<List<String>> _readSheet(XmlDocument doc, List<String> shared) {
    final rows = <int, Map<int, String>>{};
    for (final c in OfficeIO._desc(doc, 'c')) {
      final ref = OfficeIO._attr(c, 'r') ?? '';
      final m = RegExp(r'(\d+)').firstMatch(ref);
      if (m == null) continue;
      final r = int.parse(m.group(1)!) - 1;
      final col = _colIndex(ref);
      final type = OfficeIO._attr(c, 'type') ?? OfficeIO._attr(c, 't');
      String? value;
      if (type == 'inlineStr') {
        value = OfficeIO._desc(c, 't').map((t) => t.innerText).join();
      } else {
        final v = OfficeIO._kids(c, 'v').isEmpty ? null : OfficeIO._kids(c, 'v').first.innerText;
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


