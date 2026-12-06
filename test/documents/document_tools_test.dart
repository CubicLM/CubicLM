import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter/services.dart' show MissingPluginException;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:syncfusion_flutter_pdf/pdf.dart';

import 'package:cubiclm/services/documents/automata_engine.dart';
import 'package:cubiclm/services/documents/automata_types.dart';
import 'package:cubiclm/services/documents/doc_models.dart';
import 'package:cubiclm/services/documents/office_convert.dart';
import 'package:cubiclm/services/documents/office_io.dart';
import 'package:cubiclm/services/documents/pdf_images.dart';
import 'package:cubiclm/services/documents/pdf_ops.dart';
import 'package:cubiclm/views/documents/doc_catalog.dart';
import 'package:cubiclm/views/documents/doc_tool_runner.dart';

Uint8List makePdf(List<String> labels) {
  final doc = PdfDocument();
  for (final label in labels) {
    final page = doc.pages.add();
    page.graphics.drawString(
      label,
      PdfStandardFont(PdfFontFamily.helvetica, 18),
    );
  }
  return Uint8List.fromList(doc.saveSync());
}

Uint8List makeAnnotatedPdf() {
  final doc = PdfDocument();
  for (var i = 0; i < 2; i++) {
    final page = doc.pages.add();
    page.graphics.drawString(
      'Page ${i + 1}',
      PdfStandardFont(PdfFontFamily.helvetica, 18),
    );
    if (i == 0) {
      page.annotations.add(
        PdfRectangleAnnotation(
          const Rect.fromLTWH(10, 10, 80, 30),
          'Review note',
        ),
      );
    }
  }
  return Uint8List.fromList(doc.saveSync());
}

void main() {
  group('PDF organize', () {
    test('merge, split and delete pages', () async {
      final a = makePdf(['A1', 'A2']);
      final b = makePdf(['B1']);
      final merged = await PdfOps.merge([
        (bytes: a, password: null),
        (bytes: b, password: null),
      ]);
      expect((await PdfOps.probe(merged)).$1, 3);
      expect(await PdfOps.extractText(merged), contains('B1'));

      final one = await PdfOps.deletePages(merged, const {1, 3});
      expect((await PdfOps.probe(one)).$1, 1);
      expect(await PdfOps.extractText(one), contains('A2'));
      expect(await PdfOps.extractText(one), isNot(contains('B1')));
    });

    test('rotate records the new page angle', () async {
      final rotated = await PdfOps.rotate(makePdf(['R']), degrees: 90);
      final doc = await PdfOps.open(rotated);
      expect(doc.pages[0].rotation, PdfPageRotateAngle.rotateAngle90);
      doc.dispose();
    });
  });

  group('PDF security', () {
    test('protect requires a password, unlock removes it', () async {
      final locked =
          await PdfOps.protect(makePdf(['secret']), userPassword: 'cubic123');
      final probe = await PdfOps.probe(locked);
      expect(probe.$2, true);
      expect(() => PdfOps.open(locked), throwsA(isA<DocException>()));
      final unlocked = await PdfOps.unlock(locked, password: 'cubic123');
      expect((await PdfOps.probe(unlocked)).$2, false);
      expect(await PdfOps.extractText(unlocked), contains('secret'));
    });
  });

  group('images', () {
    test('image to PDF and back', () async {
      final im = img.Image(width: 60, height: 40);
      img.fill(im, color: img.ColorRgb8(200, 30, 40));
      final png = Uint8List.fromList(img.encodePng(im));
      final pdf = await PdfOps.imagesToPdf([
        DocFile(name: 'swatch.png', bytes: png),
      ]);
      expect((await PdfOps.probe(pdf)).$1, 1);
      final found = await PdfImageExtractor.extract(pdf);
      expect(found, isNotEmpty);
      expect(found.first.bytes.length, greaterThan(50));
    });
  });

  group('Office round trips', () {
    test('DOCX blocks read back', () async {
      final bytes = OfficeIO.writeDocx([
        const OfficeBlock(kind: BlockKind.heading, text: 'Report', level: 1),
        const OfficeBlock(kind: BlockKind.paragraph, text: 'Hello CubicLM'),
        const OfficeBlock(kind: BlockKind.table, table: [
          ['A', 'B'],
          ['1', '2']
        ]),
      ]);
      final doc = await OfficeIO.read(DocFile(name: 'r.docx', bytes: bytes));
      expect(doc.blocks.any((b) => b.text == 'Report'), true);
      expect(doc.blocks.any((b) => b.text == 'Hello CubicLM'), true);
      final tables =
          doc.blocks.where((b) => b.kind == BlockKind.table).toList();
      expect(tables, isNotEmpty);
      expect(tables.first.table[1][1], '2');
    });

    test('XLSX cells read back', () async {
      final bytes = OfficeIO.writeXlsx({
        'Data': [
          ['name', 'score'],
          ['a', '12'],
        ]
      });
      final doc = await OfficeIO.read(DocFile(name: 'd.xlsx', bytes: bytes));
      final table = doc.blocks.firstWhere((b) => b.kind == BlockKind.table);
      expect(table.label, 'Data');
      expect(table.table[1][1], '12');
    });

    test('Office → PDF keeps text', () async {
      const doc = OfficeDoc([
        OfficeBlock(kind: BlockKind.heading, text: 'Welcome', level: 1),
        OfficeBlock(kind: BlockKind.paragraph, text: 'Body line'),
      ], 'docx');
      final pdf = await OfficeConvert.toPdf(doc);
      final text = await PdfOps.extractText(pdf);
      expect(text, contains('Welcome'));
      expect(text, contains('Body line'));
    });

    test('PDF → DOCX / XLSX / PPTX produce real packages', () async {
      final pdf = makePdf(['Chapter One', 'some body text']);
      final doc = await OfficeConvert.pdfToDoc(pdf);
      expect(doc.blocks.isNotEmpty, true);
      expect(OfficeIO.writeDocx(doc.blocks).sublist(0, 2), [0x50, 0x4b]);

      final xlsx = await OfficeConvert.pdfToXlsx(pdf);
      expect(xlsx.sublist(0, 2), [0x50, 0x4b]);

      final pptx = await OfficeConvert.pdfToPptx(pdf);
      expect(pptx.sublist(0, 2), [0x50, 0x4b]);
    });
  });

  group('Automata Theory', () {
    test('DFA simulation and minimization', () async {
      final dfa = Automaton.sampleDfa();
      expect(AutomataEngine.run(dfa, '011').accepted, true);
      expect(AutomataEngine.run(dfa, '010').accepted, false);
      final min = AutomataEngine.minimize(dfa);
      expect(min.states.length, lessThanOrEqualTo(dfa.states.length));
      expect(AutomataEngine.run(min, '011').accepted, true);
    });

    test('regex → NFA → DFA accepts the same language', () async {
      final nfa = AutomataEngine.fromRegex('(a|b)*abb', {'a', 'b'});
      expect(AutomataEngine.run(nfa, 'abb').accepted, true);
      expect(AutomataEngine.run(nfa, 'aabb').accepted, true);
      expect(AutomataEngine.run(nfa, 'aba').accepted, false);
      final dfa = AutomataEngine.toDfa(nfa);
      for (final w in ['abb', 'aabb', 'babb', 'ababb']) {
        expect(AutomataEngine.run(dfa, w).accepted, true, reason: w);
      }
      for (final w in ['ab', 'aba', '', 'bbba']) {
        expect(AutomataEngine.run(dfa, w).accepted, false, reason: w);
      }
      final min = AutomataEngine.minimize(dfa);
      expect(AutomataEngine.run(min, 'ababb').accepted, true);
    });

    test('text round trip', () async {
      final a = Automaton.sampleNfa();
      final parsed = Automaton.fromText(a.toText());
      expect(parsed.states, a.states);
      expect(parsed.start, a.start);
      expect(AutomataEngine.run(parsed, '01').accepted,
          AutomataEngine.run(a, '01').accepted);
    });
  });

  test('page range parser', () async {
    expect(parsePageRanges('1-3,5,9-', 10), {1, 2, 3, 5, 9, 10});
    expect(parsePageRanges('4-2', 6), {2, 3, 4});
  });

  test('probe respects a supplied password', () async {
    final locked = await PdfOps.protect(makePdf(['secret']),
        userPassword: 'cubic123');
    expect((await PdfOps.probe(locked)).$2, true);
    final opened = await PdfOps.probe(locked, password: 'cubic123');
    expect(opened.$1, 1);
    expect(opened.$2, false);
    expect((await PdfOps.probe(locked, password: 'wrong')).$2, true);
  });

  test('regex complement shorthands respect the alphabet', () {
    final notDigit = AutomataEngine.fromRegex(r'\D', {'a', '0', 'b'});
    expect(AutomataEngine.run(notDigit, 'a').accepted, true);
    expect(AutomataEngine.run(notDigit, '0').accepted, false);

    final notWord = AutomataEngine.fromRegex(r'\W', {'a', '_', '-'});
    expect(AutomataEngine.run(notWord, '-').accepted, true);
    expect(AutomataEngine.run(notWord, 'a').accepted, false);
    expect(AutomataEngine.run(notWord, '_').accepted, false);

    final notSpace = AutomataEngine.fromRegex(r'\S', {'a', ' '});
    expect(AutomataEngine.run(notSpace, 'a').accepted, true);
    expect(AutomataEngine.run(notSpace, ' ').accepted, false);

    expect(() => AutomataEngine.fromRegex('(a', {'a'}),
        throwsA(isA<FormatException>()));
  });

  test('regex bounded quantifiers and anchors', () {
    final bounded = AutomataEngine.fromRegex(r'a{2,3}', {'a'});
    expect(AutomataEngine.run(bounded, 'a').accepted, false);
    expect(AutomataEngine.run(bounded, 'aa').accepted, true);
    expect(AutomataEngine.run(bounded, 'aaa').accepted, true);
    expect(AutomataEngine.run(bounded, 'aaaa').accepted, false);

    final anchored = AutomataEngine.fromRegex(r'^ab$', {'a', 'b'});
    expect(AutomataEngine.run(anchored, 'ab').accepted, true);
    expect(AutomataEngine.run(anchored, 'ba').accepted, false);
  });

  test('automaton text round trip preserves DFA kind', () {
    final dfa = Automaton.sampleDfa();
    expect(Automaton.fromText(dfa.toText()).isDfa, true);
    final nfa = Automaton.sampleNfa();
    expect(Automaton.fromText(nfa.toText()).isDfa, false);
  });

  test('Automaton DOT and TikZ export', () {
    final dfa = Automaton.sampleDfa();
    expect(dfa.toDot(), contains('digraph'));
    expect(dfa.toTikz(), contains('tikzpicture'));
  });

  test('Watermark, Metadata, and SVG export', () async {
    final pdf = makePdf(['Test Page']);
    final watermarked = await PdfOps.watermark(pdf, text: 'CONFIDENTIAL');
    expect(watermarked, isNotEmpty);

    final metadataPdf = await PdfOps.updateMetadata(pdf, title: 'Test Title', author: 'CubicLM', subject: 'Sub', keywords: 'Key');
    expect(metadataPdf, isNotEmpty);

    final svgs = await PdfOps.pdfToSvg(pdf);
    expect(svgs, isNotEmpty);
    expect(String.fromCharCodes(svgs.first.bytes), contains('<svg'));
  });

  test('Advanced PDF compression', () async {
    final pdf = makePdf(['Compression test page']);
    final res = await PdfOps.compress(pdf);
    expect(res.bytes, isNotEmpty);
    expect(res.after, greaterThan(0));
    expect(res.after, lessThanOrEqualTo(res.before));

    final small =
        await PdfOps.compress(pdf, quality: 50, maxDpi: 100);
    expect((await PdfOps.probe(small.bytes)).$1, 1);
    expect(small.after, lessThanOrEqualTo(small.before));
  });

  test('extracting pages keeps annotations on retained pages', () async {
    final pdf = makeAnnotatedPdf();
    final extracted = await PdfOps.extractPages(pdf, [1]);
    final doc = await PdfOps.open(extracted);
    try {
      expect(doc.pages.count, 1);
      expect(doc.pages[0].annotations.count, 1);
    } finally {
      doc.dispose();
    }
  });

  test('merge keeps annotations on the first document', () async {
    final merged = await PdfOps.merge([
      (bytes: makeAnnotatedPdf(), password: null),
      (bytes: makePdf(['Appendix']), password: null),
    ]);
    final doc = await PdfOps.open(merged);
    try {
      expect(doc.pages.count, 3);
      expect(doc.pages[0].annotations.count, 1);
    } finally {
      doc.dispose();
    }
  });

  test('metadata fields round-trip', () async {
    final pdf = await PdfOps.updateMetadata(
      makePdf(['Meta']),
      title: 'Quarterly Report',
      author: 'Abir',
      subject: 'Finance',
      keywords: 'alpha, beta',
    );
    final doc = await PdfOps.open(pdf);
    try {
      expect(doc.documentInformation.title, 'Quarterly Report');
      expect(doc.documentInformation.author, 'Abir');
      expect(doc.documentInformation.subject, 'Finance');
      expect(doc.documentInformation.keywords, 'alpha, beta');
    } finally {
      doc.dispose();
    }
  });

  test('watermark honours position, angle and font size', () async {
    final pdf = await PdfOps.watermark(
      makePdf(['Body text']),
      text: 'DRAFT',
      opacity: 0.5,
      angle: 0,
      position: 'bottom',
      fontSize: 20,
    );
    expect(await PdfOps.extractText(pdf), contains('DRAFT'));
  });

  test('signature presence check finds no signature in a plain PDF', () async {
    expect(PdfOps.signatureCount(makePdf(['Plain'])), 0);
  });

  group('runner text options', () {
    DocToolSpec spec(String id) =>
        docTools.firstWhere((t) => t.id == id);

    test('watermark stamps the custom text, not the summary focus', () async {
      final opt = DocOptions()..watermarkText = 'SECRET99';
      final out = await DocToolRunner.run(
        spec('watermark_pdf'),
        [DocFile(name: 'a.pdf', bytes: makePdf(['Body']))],
        opt,
      );
      expect(await PdfOps.extractText(out.single.bytes), contains('SECRET99'));
    });

    test('redaction removes the requested keyword', () async {
      final opt = DocOptions()..redactKeyword = 'Alpha';
      try {
        final out = await DocToolRunner.run(
          spec('pdf_redaction'),
          [DocFile(name: 'a.pdf', bytes: makePdf(['Alpha secret token']))],
          opt,
        );
        expect(await PdfOps.extractText(out.single.bytes),
            isNot(contains('Alpha')));
      } catch (e) {
        // Rasterization needs the platform PDF renderer (printing/pdfium),
        // unavailable in unit tests — covered on-device instead.
        final msg = e.toString();
        if (e is MissingPluginException ||
            msg.contains('binary messenger') ||
            msg.contains('Printing')) {
          markTestSkipped('Printing.raster unavailable in unit tests');
          return;
        }
        rethrow;
      }
    });
  });

  group('legacy office sniffing', () {
    test('a .doc that is really a DOCX zip parses', () async {
      final bytes = OfficeIO.writeDocx([
        const OfficeBlock(kind: BlockKind.paragraph, text: 'Sniffed fine'),
      ]);
      final doc = await OfficeIO.read(DocFile(name: 'old.doc', bytes: bytes));
      expect(doc.blocks.any((b) => b.text == 'Sniffed fine'), true);
    });

    test('a true binary .doc gets a clear, actionable error', () async {
      final ole = Uint8List.fromList(
          [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1, 0, 0, 0, 0]);
      expect(
        () => OfficeIO.read(DocFile(name: 'old.doc', bytes: ole)),
        throwsA(isA<DocException>()
            .having((e) => e.message, 'message',
                contains('Legacy binary'))),
      );
    });
  });
}
