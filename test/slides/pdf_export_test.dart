import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/utils/slide_deck.dart';
import 'package:cubiclm/utils/slide_pdf.dart';

void main() {
  test('deckToPdf emits a real multi-page PDF, not markdown text', () async {
    final slides = [
      Slide(title: 'Cover', subtitle: 'Sub', layout: 'cover'),
      Slide(title: 'Points', points: const ['A', 'B'], layout: 'bullets'),
      Slide(
        title: 'Table',
        tableData: const [
          ['H1', 'H2'],
          ['a', 'b'],
        ],
        layout: 'table',
      ),
    ];
    final bytes = await deckToPdf('Deck', slides);
    final header = utf8.decode(bytes.take(8).toList(), allowMalformed: true);
    final tail = utf8.decode(bytes.skip(bytes.length - 16).toList(),
        allowMalformed: true);

    expect(header, startsWith('%PDF'));
    expect(bytes.length, greaterThan(1500));
    expect(tail, contains('%%EOF'));
  });

  test('every layout can be rendered without throwing', () async {
    final layouts = [
      'cover',
      'section',
      'bullets',
      'icongrid',
      'bignumber',
      'split',
      'fullimage',
      'quote',
      'stats',
      'chart',
      'table',
      'timeline',
      'process',
      'comparison',
      'summary',
    ];
    final slides = [
      for (final layout in layouts)
        Slide(
          title: layout,
          points: const ['point one', 'point two'],
          layout: layout,
          stats: const [
            {'value': '42%', 'label': 'growth'},
          ],
          steps: const [
            {'label': 'Step', 'sub': 'detail'},
          ],
          tableData: const [
            ['h'],
            ['v'],
          ],
          chartData: const {
            'type': 'bar',
            'items': [
              {'label': 'A', 'value': '4'},
            ],
          },
        ),
    ];
    final bytes = await deckToPdf('All', slides);
    expect(utf8.decode(bytes.take(8).toList(), allowMalformed: true),
        startsWith('%PDF'));
  });
}
