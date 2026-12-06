import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/controllers/slide_deck_controller.dart';
import 'package:cubiclm/services/stock_image_service.dart';
import 'package:cubiclm/utils/slide_deck.dart';
import 'package:cubiclm/utils/slide_design.dart';

void main() {
  group('fallbackSlideFromOutline (per-card failure net)', () {
    test('bullets card keeps outline points, layout and image query', () {
      final s = SlideDesignPass.fallbackSlideFromOutline(SlideOutline(
        title: 'Why it matters',
        layout: 'bullets',
        intent: 'Hook the audience',
        imageQuery: 'city skyline at dawn',
        keyPoints: ['One', 'Two', 'Three'],
      ));
      expect(s.title, 'Why it matters');
      expect(s.layout, 'bullets');
      expect(s.points, ['One', 'Two', 'Three']);
      expect(s.imagePrompt, 'city skyline at dawn');
      expect(s.notes, 'Hook the audience');
    });

    test('chart card parses "Label: value" key points into chartData', () {
      final s = SlideDesignPass.fallbackSlideFromOutline(SlideOutline(
        title: 'Growth',
        layout: 'chart',
        keyPoints: ['2023: 42', '2024: 57', '2025: 81'],
      ));
      expect(s.chartData['type'], 'bar');
      final items = s.chartData['items'] as List;
      expect(items.length, 3);
      expect(items.first, {'label': '2023', 'value': '42'});
    });

    test('stats layout converts "42%: label" points into stats', () {
      final s = SlideDesignPass.fallbackSlideFromOutline(SlideOutline(
        title: 'Impact',
        layout: 'stats',
        keyPoints: ['42%: cost cut', '3.5x: faster onboarding'],
      ));
      expect(
          s.stats.any((e) => e['value'] == '42%' && e['label'] == 'cost cut'),
          isTrue);
      expect(
          s.stats.any(
              (e) => e['value'] == '3.5x' && e['label'] == 'faster onboarding'),
          isTrue);
    });

    test('budgets still enforced on fallback cards', () {
      final s = SlideDesignPass.fallbackSlideFromOutline(SlideOutline(
        title: 'Too much',
        layout: 'bullets',
        keyPoints: List.generate(12, (i) => 'Point $i'),
      ));
      expect(s.points.length, SlideDesignPass.pointBudgets['bullets']);
    });
  });

  group('design pass audit + fixes', () {
    List<Slide> deckOf(List<String> layouts) => [
          for (var i = 0; i < layouts.length; i++)
            Slide(title: 'S${i + 1}', layout: layouts[i], points: const ['x']),
        ];

    test('audit flags three same-layout cards in a row', () {
      final issues = SlideDesignPass.audit(
          deckOf(['cover', 'bullets', 'bullets', 'bullets', 'summary']));
      expect(issues.join(' '), contains('in a row'));
    });

    test('audit flags missing cover/summary bookends', () {
      final issues =
          SlideDesignPass.audit(deckOf(['bullets', 'icongrid', 'chart']));
      expect(issues.join(' '), contains('should be a cover'));
      expect(issues.join(' '), contains('summary'));
    });

    test('applyAuditFixes applies trim/layout/shorten_title, ignores junk', () {
      final slides = deckOf(['cover', 'bullets', 'bullets', 'summary']);
      slides[1].points = List.generate(9, (i) => 'p$i');
      final applied = SlideDesignPass.applyAuditFixes(slides, [
        {'index': 2, 'action': 'trim', 'value': ''},
        {'index': 3, 'action': 'layout', 'value': 'icongrid'},
        {'index': 4, 'action': 'shorten_title', 'value': 'Wrap up'},
        {'index': 99, 'action': 'trim', 'value': ''},
        {'index': 1, 'action': 'explode', 'value': 'x'},
        'not a map',
      ]);
      expect(applied, 3);
      expect(slides[1].points.length,
          SlideDesignPass.pointBudgets['bullets']);
      expect(slides[2].layout, 'icongrid');
      expect(slides[3].title, 'Wrap up');
    });

    test('variant rhythm: section accent, last summary dark, alternating soft', () {
      final slides =
          deckOf(['cover', 'bullets', 'section', 'bullets', 'summary']);
      SlideDesignPass.applyDeck(slides);
      expect(slides[2].variant, 'accent');
      expect(slides[2].sectionNo, 1);
      expect(slides.last.variant, 'dark');
      expect(slides[1].variant, 'plain');
      expect(slides[3].variant, 'soft');
    });
  });

  group('theme presets', () {
    test('applyThemePreset carries design tokens and preserves logo', () {
      final c = SlideDeckController();
      c.theme.value = SlideDeckTheme(
        name: 'Brand',
        primaryColor: '#111111',
        secondaryColor: '#222222',
        backgroundColor: '#000000',
        textColor: '#ffffff',
        accentColor: '#111111',
        fontHeading: 'Inter',
        fontBody: 'Inter',
        logoBytes: const [1, 2, 3],
      );
      c.applyThemePreset('Ocean');
      expect(c.theme.value.name, 'Ocean');
      expect(c.theme.value.cardStyle, 'shadow');
      expect(c.theme.value.backgroundStyle, 'gradient');
      expect(c.theme.value.decorStyle, 'waves');
      expect(c.theme.value.fontHeading, 'Space Grotesk');
      expect(c.theme.value.logoBytes, [1, 2, 3]);

      c.applyThemePreset('Paper');
      expect(c.theme.value.cardStyle, 'filled');
      expect(c.theme.value.backgroundStyle, 'grid');
      expect(c.theme.value.logoBytes, [1, 2, 3]);
    });
  });

  group('text amount', () {
    test('budgets scale Minimal < Concise < Extensive (capped)', () {
      expect(SlideDesignPass.budgetFor('bullets', amount: 'Minimal'), 4);
      expect(SlideDesignPass.budgetFor('bullets', amount: 'Concise'), 6);
      expect(SlideDesignPass.budgetFor('bullets', amount: 'Detailed'), 7);
      expect(SlideDesignPass.budgetFor('bullets', amount: 'Extensive'), 8);
    });

    test('density audit follows the amount ceiling', () {
      final wordy = List.filled(35, 'word').join(' ');
      final slides = [
        Slide(title: 'Cover', layout: 'cover'),
        Slide(title: 'Deep', layout: 'bullets', points: [wordy, wordy, wordy]),
        Slide(title: 'End', layout: 'summary'),
      ];
      final concise = SlideDesignPass.audit(slides, amount: 'Concise');
      final detailed = SlideDesignPass.audit(slides, amount: 'Detailed');
      expect(concise.join(' '), contains('too dense'));
      expect(detailed.join(' '), isNot(contains('too dense')));
    });

    test('amount guidance reaches card prompts', () {
      final minimal = cardSystemPrompt(
          layout: 'bullets', style: 'Professional', amount: 'Minimal');
      expect(minimal, contains('MINIMAL'));
      final extensive = cardSystemPrompt(
          layout: 'bullets', style: 'Professional', amount: 'Extensive');
      expect(extensive, contains('EXTENSIVE'));
    });
  });

  group('outlineFromPastedText', () {
    test('--- separators make one card per block', () {
      final items = SlideDesignPass.outlineFromPastedText(
          'Our strategy\n- Key point 1\n- Key point 2\n---\nKey metrics\n- Revenue grew 42%\n- Churn fell');
      expect(items.length, 2);
      expect(items.first.title, 'Our strategy');
      expect(items.first.keyPoints, ['Key point 1', 'Key point 2']);
      expect(items.last.title, 'Key metrics');
      expect(items.last.keyPoints, contains('Revenue grew 42%'));
    });

    test('markdown headings start new cards without separators', () {
      final items = SlideDesignPass.outlineFromPastedText(
          '## Intro\n- Hello\n## Market\n- Size');
      expect(items.map((e) => e.title).toList(), ['Intro', 'Market']);
    });
  });

  group('specialized layouts', () {
    test('faq normalize pairs alternating Q/A lines into steps', () {
      final s = Slide(
        title: 'FAQ',
        layout: 'faq',
        points: const ['Shipping cost?', 'Free over \$50', 'Returns?', '30 days'],
      );
      SlideDesignPass.normalizeStructure(s);
      expect(s.steps.length, 2);
      expect(s.steps.first['label'], 'Shipping cost?');
      expect(s.steps.first['sub'], 'Free over \$50');
    });

    test('faq normalize splits "Question? Answer" single lines', () {
      final s = Slide(
        title: 'FAQ',
        layout: 'faq',
        points: const ['Warranty? Two years included'],
      );
      SlideDesignPass.normalizeStructure(s);
      expect(s.steps.single['label'], 'Warranty?');
      expect(s.steps.single['sub'], 'Two years included');
    });

    test('pricing normalize builds tableData from plan columns', () {
      final s = Slide(
        title: 'Plans',
        layout: 'pricing',
        columnsHeading: const ['Basic', 'Pro'],
        columns: const [
          ['\$9/mo', '1 project'],
          ['\$29/mo', 'Unlimited projects'],
        ],
      );
      SlideDesignPass.normalizeStructure(s);
      expect(s.tableData.first, ['Basic', 'Pro']);
      expect(s.tableData[1], ['\$9/mo', '\$29/mo']);
      expect(s.tableData[2][1], 'Unlimited projects');
    });

    test('team/showcase budgets exist', () {
      expect(SlideDesignPass.budgetFor('team'), 4);
      expect(SlideDesignPass.budgetFor('showcase'), 4);
    });
  });

  group('smart icon matching', () {
    test('keywords pick relevant icons', () {
      expect(SlideDesignPass.iconForPoint('Revenue grew 42%', 0),
          'dollar-sign');
      expect(SlideDesignPass.iconForPoint('Secure payments', 0), 'shield');
      expect(SlideDesignPass.iconForPoint('Fast onboarding', 0), 'zap');
      expect(SlideDesignPass.iconForPoint('Our global team', 0), 'users');
    });

    test('fillIcons smart-matches missing slots, keeps explicit ones', () {
      final s = Slide(
        title: 'Why us',
        layout: 'icongrid',
        points: const ['Revenue growth', 'Secure by default'],
        icons: const ['star', ''],
      );
      SlideDesignPass.fillIcons(s);
      expect(s.icons, ['star', 'shield']);
    });
  });

  group('csv chart import', () {
    test('parses labels + first numeric column', () {
      const csv = 'Month,Revenue,Cost\nJan,120,80\nFeb,150,95\nMar,180,110';
      final data = chartDataFromCsv(csv);
      expect(data, isNotNull);
      final items = data!['items'] as List;
      expect(items.length, 3);
      expect(items.first, {'label': 'Jan', 'value': '120'});
      expect(items.last, {'label': 'Mar', 'value': '180'});
    });

    test('google sheet urls normalize to csv export (gid preserved)', () {
      expect(
        googleSheetCsvUrl(
            'https://docs.google.com/spreadsheets/d/ABC123/edit#gid=42'),
        'https://docs.google.com/spreadsheets/d/ABC123/export?format=csv&gid=42',
      );
      expect(
        googleSheetCsvUrl('https://example.com/nope'),
        isNull,
      );
    });

    test('semicolon and quoted cells parse; non-numeric gives null', () {
      final semi = chartDataFromCsv('City;Sales\n"New York";42\nLA;17');
      expect(semi, isNotNull);
      expect((semi!['items'] as List).first['label'], 'New York');
      expect(chartDataFromCsv('A,B\nx,y\nz,w'), isNull);
      expect(chartDataFromCsv('only one row'), isNull);
    });
  });

  group('per-card prompts', () {
    test('card prompt locks the outline layout and schema', () {
      final sys = cardSystemPrompt(layout: 'chart', style: 'Professional');
      expect(sys, contains('"chart"'));
      expect(sys, contains('chartData'));
      final user = cardUserPrompt(
        topic: 'EV market',
        index: 3,
        total: 8,
        title: 'Adoption curve',
        intent: 'Show growth',
        layout: 'chart',
        keyPoints: ['2024: 18%'],
        prevTitle: 'Problem',
        nextTitle: 'Impact',
      );
      expect(user, contains('Card 3 of 8'));
      expect(user, contains('Adoption curve'));
      expect(user, contains('2024: 18%'));
    });
  });

  group('stock search terms', () {
    test('long image briefs narrow to searchable nouns', () {
      final terms = StockImageService.searchTermsFor(
          'a photorealistic abstract quantum computer core with glowing blue circuits');
      expect(terms.contains('photorealistic'), isFalse);
      expect(terms.contains('quantum'), isTrue);
      expect(terms.split(' ').length, lessThanOrEqualTo(6));
    });
  });
}
