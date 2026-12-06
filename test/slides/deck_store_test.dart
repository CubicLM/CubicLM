import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/slide_deck_store.dart';
import 'package:cubiclm/utils/slide_deck.dart';
import 'package:cubiclm/utils/slide_pdf.dart';
import 'package:cubiclm/utils/slide_pptx.dart';

SlideDeckTheme themeWithLogo() => SlideDeckTheme(
      name: 'Brand',
      primaryColor: '#112233',
      secondaryColor: '#445566',
      backgroundColor: '#000000',
      textColor: '#ffffff',
      accentColor: '#112233',
      fontHeading: 'Inter',
      fontBody: 'Inter',
      logoBytes: const [9, 8, 7],
    );

void main() {
  late Directory tempDir;
  late SlideDeckStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('slide_deck_store_test');
    store = SlideDeckStore(rootOverride: tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('save → list → reopen keeps slides, photo bytes, theme and size', () async {
    final deck = SavedSlideDeck(
      id: 'deck_1',
      name: 'EV Market',
      updatedAt: DateTime.now(),
      body: 'outline',
      aspectName: 'Tall (4:3)',
      theme: themeWithLogo(),
      slides: [
        Slide(title: 'Cover', layout: 'cover', subtitle: '2026'),
        Slide(
          title: 'Split',
          layout: 'split',
          points: const ['Text beside photo'],
          imageBytes: const [1, 2, 3, 4],
          imageCredit: 'Photo by Ann · CC BY',
          imageSource: 'stock',
        ),
      ],
    );
    await store.save(deck);

    final decks = await store.listDecks();
    expect(decks.length, 1);
    final loaded = decks.single;
    expect(loaded.name, 'EV Market');
    expect(loaded.aspectName, 'Tall (4:3)');
    expect(loaded.theme.primaryColor, '#112233');
    expect(loaded.theme.logoBytes, [9, 8, 7]);
    expect(loaded.slideCount, 2);
    final photo = loaded.slides[1];
    expect(photo.imageBytes, [1, 2, 3, 4]);
    expect(photo.imageCredit, 'Photo by Ann · CC BY');
    expect(photo.imageSource, 'stock');
  });

  test('delete removes only that deck; corrupt files are skipped', () async {
    await store.save(SavedSlideDeck(
      id: 'deck_a',
      name: 'A',
      updatedAt: DateTime.now(),
      theme: themeWithLogo(),
      slides: [Slide(title: 'Only', layout: 'bullets')],
    ));
    await File('${tempDir.path}/broken.json').writeAsString('{nope');
    expect((await store.listDecks()).length, 1);
    await store.delete('deck_a');
    expect(await store.listDecks(), isEmpty);
  });

  group('slide-size exports', () {
    final slides = [Slide(title: 'Tall deck', layout: 'cover')];

    test('Tall (4:3) PPTX declares screen4x3 page size', () async {
      final bytes =
          await deckToPptx('Tall', slides, aspect: 4 / 3);
      final archive = ZipDecoder().decodeBytes(bytes);
      final pres = archive.files
          .firstWhere((f) => f.name == 'ppt/presentation.xml');
      final xml = utf8.decode(pres.content as List<int>);
      expect(xml, contains('screen4x3'));
      expect(xml, contains('cx="9144000"'));
    });

    test('Traditional PPTX stays 16:9 by default', () async {
      final bytes = await deckToPptx('Wide', slides);
      final archive = ZipDecoder().decodeBytes(bytes);
      final pres = archive.files
          .firstWhere((f) => f.name == 'ppt/presentation.xml');
      final xml = utf8.decode(pres.content as List<int>);
      expect(xml, contains('screen16x9'));
      expect(xml, contains('cx="12192000"'));
    });

    test('Tall PDF pages are 4:3 (960x720)', () async {
      final bytes = await deckToPdf('Tall', slides, aspect: 4 / 3);
      final text = ascii.decode(bytes, allowInvalid: true);
      expect(text, contains('960'));
      expect(text, contains('720'));
    });
  });
}
