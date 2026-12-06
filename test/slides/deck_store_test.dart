import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/slide_deck_store.dart';
import 'package:cubiclm/utils/lucide_catalog.dart';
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

  group('brand kits', () {
    test('save/list/delete custom themes round-trip', () async {
      expect(await store.listThemes(), isEmpty);
      await store.saveTheme(themeWithLogo().copyWith(name: 'Acme Corp'));
      await store.saveTheme(themeWithLogo().copyWith(name: 'Beta LLC'));
      var themes = await store.listThemes();
      expect(themes.map((t) => t.name), containsAll(['Acme Corp', 'Beta LLC']));
      expect(themes.first.logoBytes, [9, 8, 7]);

      // Re-saving the same name replaces instead of duplicating.
      await store.saveTheme(themeWithLogo()
          .copyWith(name: 'Acme Corp', primaryColor: '#ff0000'));
      themes = await store.listThemes();
      expect(themes.where((t) => t.name == 'Acme Corp').length, 1);
      expect(themes.firstWhere((t) => t.name == 'Acme Corp').primaryColor,
          '#ff0000');

      await store.deleteTheme('Acme Corp');
      themes = await store.listThemes();
      expect(themes.map((t) => t.name), ['Beta LLC']);
    });
  });

  group('lucide catalog', () {
    test('resolves kebab, compact and camelCase spellings', () {
      expect(lucideIconByName('bar-chart'), isNotNull);
      expect(lucideIconByName('BarChart2'), isNotNull);
      expect(lucideIconByName('alarm-clock-off'), isNotNull);
      expect(lucideIconByName('definitely-not-an-icon'), isNull);
      expect(kLucideCatalog.length, greaterThan(1000));
    });

    test('animation fields round-trip through the store', () async {
      final deck = SavedSlideDeck(
        id: 'deck_anim',
        name: 'Anim',
        updatedAt: DateTime.now(),
        theme: themeWithLogo(),
        slides: [
          Slide(
            title: 'Moves',
            layout: 'bullets',
            points: const ['One'],
            titleAnim: 'fade',
            bodyAnim: 'slideUp',
            imageAnim: 'zoom',
            animStaggerMs: 240,
          ),
        ],
      );
      await store.save(deck);
      final loaded = (await store.listDecks()).single;
      expect(loaded.slides.single.titleAnim, 'fade');
      expect(loaded.slides.single.bodyAnim, 'slideUp');
      expect(loaded.slides.single.imageAnim, 'zoom');
      expect(loaded.slides.single.animStaggerMs, 240);
    });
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

    test('team/pricing/faq layouts export real text to PPTX', () async {
      Future<String> xmlFor(Slide s) async {
        final bytes = await deckToPptx('T', [s]);
        final archive = ZipDecoder().decodeBytes(bytes);
        final f =
            archive.files.firstWhere((f) => f.name == 'ppt/slides/slide1.xml');
        return utf8.decode(f.content as List<int>);
      }

      final team = await xmlFor(Slide(
        title: 'Team',
        layout: 'team',
        points: const ['Abir: CEO', 'Nusrat: Design Lead'],
      ));
      expect(team, contains('Abir'));
      expect(team, contains('Design Lead'));

      final pricing = await xmlFor(Slide(
        title: 'Plans',
        layout: 'pricing',
        columnsHeading: const ['Basic', 'Pro'],
        columns: const [
          ['\$9/mo', '1 project'],
          ['\$29/mo', 'Unlimited'],
        ],
      ));
      expect(pricing, contains('Basic'));
      expect(pricing, contains('Unlimited'));

      final faq = await xmlFor(Slide(
        title: 'FAQ',
        layout: 'faq',
        steps: const [
          {'label': 'Shipping?', 'sub': 'Free over \$50'},
        ],
      ));
      expect(faq, contains('Shipping?'));
      expect(faq, contains('Free over'));
    });

    test('shape widgets export as native PPTX autoshapes', () async {
      final slide = Slide(
        title: 'Shapes',
        layout: 'bullets',
        points: const ['Point'],
        widgets: [
          {'type': 'shape', 'kind': 'star', 'color': '#ff0000'},
          {'type': 'shape', 'kind': 'circle', 'color': '#00ff00'},
        ],
      );
      final bytes = await deckToPptx('T', [slide]);
      final archive = ZipDecoder().decodeBytes(bytes);
      final f =
          archive.files.firstWhere((f) => f.name == 'ppt/slides/slide1.xml');
      final xml = utf8.decode(f.content as List<int>);
      expect(xml, contains('prst="star5"'));
      expect(xml, contains('prst="ellipse"'));
      expect(xml, contains('FF0000'));
    });

    test('donut and line charts export as native shapes', () async {
      Future<String> xmlFor(Slide s) async {
        final bytes = await deckToPptx('T', [s]);
        final archive = ZipDecoder().decodeBytes(bytes);
        final f =
            archive.files.firstWhere((f) => f.name == 'ppt/slides/slide1.xml');
        return utf8.decode(f.content as List<int>);
      }

      final donut = await xmlFor(Slide(
        title: 'Share',
        layout: 'chart',
        chartData: {
          'type': 'donut',
          'items': [
            {'label': 'A', 'value': '60'},
            {'label': 'B', 'value': '40'},
          ],
        },
      ));
      expect(donut, contains('prst="blockArc"'));
      expect(donut, contains('val -5400000'));

      final line = await xmlFor(Slide(
        title: 'Trend',
        layout: 'chart',
        chartData: {
          'type': 'line',
          'items': [
            {'label': 'Jan', 'value': '10'},
            {'label': 'Feb', 'value': '30'},
          ],
        },
      ));
      expect(line, contains('straightConnector1'));
    });

    test('Tall PDF pages are 4:3 (960x720)', () async {
      final bytes = await deckToPdf('Tall', slides, aspect: 4 / 3);
      final text = ascii.decode(bytes, allowInvalid: true);
      expect(text, contains('960'));
      expect(text, contains('720'));
    });
  });
}
