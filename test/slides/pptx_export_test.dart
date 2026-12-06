import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/utils/slide_deck.dart';
import 'package:cubiclm/utils/slide_pptx.dart';

Future<String> slideXml(Slide slide) async {
  final bytes = await deckToPptx('Test deck', [slide]);
  final archive = ZipDecoder().decodeBytes(bytes);
  final file = archive.files.firstWhere((f) => f.name == 'ppt/slides/slide1.xml');
  return utf8.decode(file.content as List<int>);
}

void main() {
  group('PPTX export covers every layout', () {
    test('cover renders hero title + subtitle + meta', () async {
      final xml = await slideXml(Slide(
        title: 'Launch Deck',
        subtitle: 'Q3 review',
        points: const ['Abir · 2026'],
        layout: 'cover',
      ));
      expect(xml, contains('Launch Deck'));
      expect(xml, contains('Q3 review'));
      expect(xml, contains('Abir'));
    });

    test('section renders the ghost section number', () async {
      final xml = await slideXml(Slide(
        title: 'Architecture',
        layout: 'section',
        sectionNo: 2,
      ));
      expect(xml, contains('Architecture'));
      expect(xml, contains('<a:t>2</a:t>'));
    });

    test('icongrid renders every point', () async {
      final xml = await slideXml(Slide(
        title: 'Features',
        points: const ['Fast', 'Offline', 'Private'],
        layout: 'icongrid',
      ));
      expect(xml, contains('Fast'));
      expect(xml, contains('Offline'));
      expect(xml, contains('Private'));
    });

    test('bignumber renders stat values and labels', () async {
      final xml = await slideXml(Slide(
        title: 'Impact',
        stats: const [
          {'value': '3.5x', 'label': 'faster builds'},
        ],
        layout: 'bignumber',
      ));
      expect(xml, contains('3.5x'));
      expect(xml, contains('faster builds'));
    });

    test('split includes the image relationship when bytes exist', () async {
      final xml = await slideXml(Slide(
        title: 'Split view',
        points: const ['Left content'],
        layout: 'split',
        imageBytes: base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII='),
      ));
      expect(xml, contains('Left content'));
      expect(xml, contains('<p:pic>'));
    });

    test('fullimage is full-bleed with overlay text', () async {
      final xml = await slideXml(Slide(
        title: 'Hero image',
        subtitle: 'overlay line',
        layout: 'fullimage',
        imageBytes: base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII='),
      ));
      expect(xml, contains('Hero image'));
      expect(xml, contains('<p:pic>'));
    });

    test('process renders numbered steps with subs', () async {
      final xml = await slideXml(Slide(
        title: 'Workflow',
        steps: const [
          {'label': 'Design', 'sub': 'tokens first'},
          {'label': 'Build', 'sub': 'generate files'},
        ],
        layout: 'process',
      ));
      expect(xml, contains('Design'));
      expect(xml, contains('tokens first'));
      expect(xml, contains('<a:t>1</a:t>'));
      expect(xml, contains('<a:t>2</a:t>'));
    });

    test('table renders headers and cells (previously dropped)', () async {
      final xml = await slideXml(Slide(
        title: 'Comparison table',
        tableData: const [
          ['Plan', 'Price'],
          ['Free', '\$0'],
          ['Pro', '\$12'],
        ],
        layout: 'table',
      ));
      expect(xml, contains('Plan'));
      expect(xml, contains('Price'));
      expect(xml, contains('Free'));
      expect(xml, contains('Pro'));
    });

    test('timeline uses structured steps when present', () async {
      final xml = await slideXml(Slide(
        title: 'Roadmap',
        steps: const [
          {'label': '2024', 'sub': 'First release'},
        ],
        layout: 'timeline',
      ));
      expect(xml, contains('2024: First release'));
    });

    test('comparison renders column headings', () async {
      final xml = await slideXml(Slide(
        title: 'Before vs after',
        columnsHeading: const ['Before', 'After'],
        columns: const [
          ['Old way'],
          ['New way'],
        ],
        layout: 'comparison',
      ));
      expect(xml, contains('Before'));
      expect(xml, contains('After'));
      expect(xml, contains('Old way'));
      expect(xml, contains('New way'));
    });
  });
}
