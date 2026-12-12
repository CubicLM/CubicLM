import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/tools/document_tools.dart';
import 'package:cubiclm/services/tools/tool_interface.dart';

ToolContext _ctx(String workspace) => ToolContext(
      workspacePath: workspace,
      approve: (_, __) async => true,
    );

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('doc_tools_');
  });

  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  group('markdownToBlocks', () {
    test('headings, bullets, tables, paragraphs', () {
      final blocks = markdownToBlocks('''
# Title Here

Intro paragraph text.

## Section
- first point
- second point

| A | B |
|---|---|
| 1 | 2 |

Closing.
''');
      expect(blocks.length, greaterThanOrEqualTo(5));
      expect(blocks.first.text, contains('Title Here'));
      final table = blocks.firstWhere((b) => b.table.isNotEmpty);
      expect(table.table.first, ['A', 'B']);
      expect(table.table.last, ['1', '2']);
    });
  });

  group('make_document + read_document roundtrip', () {
    test('creates pdf+docx+md and reads text back', () async {
      final make = MakeDocumentTool();
      final res = await make.execute({
        'title': 'Quarterly Report',
        'markdown':
            '# Quarterly Report\n\nRevenue grew steadily.\n\n- Sales up\n- Costs down\n',
      }, _ctx(tmp.path));
      expect(res.success, isTrue, reason: res.output);
      expect(res.modifiedFiles, contains('quarterly-report.pdf'));
      expect(res.modifiedFiles, contains('quarterly-report.docx'));
      expect(res.modifiedFiles, contains('quarterly-report.md'));

      final read = ReadDocumentTool();
      final pdfText = await read.execute(
          {'path': 'quarterly-report.pdf'}, _ctx(tmp.path));
      expect(pdfText.success, isTrue, reason: pdfText.output);
      // PDF text extraction is word-per-line; normalize whitespace.
      final flatPdf =
          pdfText.output.replaceAll(RegExp(r'\s+'), ' ');
      expect(flatPdf, contains('Quarterly Report'), reason: pdfText.output);
      expect(flatPdf, contains('Revenue grew'), reason: pdfText.output);

      final docxText = await read.execute(
          {'path': 'quarterly-report.docx'}, _ctx(tmp.path));
      expect(docxText.success, isTrue, reason: docxText.output);
      expect(docxText.output, contains('Sales up'));
    });

    test('read_document pages long text by offset', () async {
      final longText = List.filled(300, 'word').join(' '); // ~1500 chars
      await File('${tmp.path}/big.txt').writeAsString(longText);
      final read = ReadDocumentTool();
      final page1 = await read.execute(
          {'path': 'big.txt', 'max_chars': 1000}, _ctx(tmp.path));
      expect(page1.success, isTrue);
      expect(page1.output, contains('start_offset=1000'));
      final page2 = await read.execute(
          {'path': 'big.txt', 'start_offset': 1000, 'max_chars': 1000},
          _ctx(tmp.path));
      expect(page2.success, isTrue);
      expect(page2.output, isNot(contains('continues at')));
    });

    test('read_document rejects traversal and missing files', () async {
      final read = ReadDocumentTool();
      final bad = await read.execute(
          {'path': '../secret.pdf'}, _ctx(tmp.path));
      expect(bad.success, isFalse);
      final missing = await read.execute(
          {'path': 'nope.pdf'}, _ctx(tmp.path));
      expect(missing.success, isFalse);
    });

    test('make_document from content_path', () async {
      await File('${tmp.path}/notes.md')
          .writeAsString('# Meeting Notes\n\nDiscussed roadmap.\n');
      final make = MakeDocumentTool();
      final res = await make.execute({
        'content_path': 'notes.md',
        'format': 'pdf',
      }, _ctx(tmp.path));
      expect(res.success, isTrue, reason: res.output);
      expect(res.modifiedFiles, contains('meeting-notes.pdf'));
      expect(await File('${tmp.path}/meeting-notes.pdf').exists(), isTrue);
    });
  });
}
