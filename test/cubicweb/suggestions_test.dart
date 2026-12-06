import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/controllers/agent_controller.dart';

void main() {
  group('suggestionChipsFor', () {
    List<String> run({
      String topic = '',
      String projectName = '',
      String framework = 'Single HTML',
      int fileCount = 8,
      List<String> filePaths = const ['index.html', 'README.md'],
      bool hasError = false,
      String lastUserText = '',
      bool hasProject = true,
    }) =>
        suggestionChipsFor(
          topic: topic,
          projectName: projectName,
          framework: framework,
          fileCount: fileCount,
          filePaths: filePaths,
          hasError: hasError,
          lastUserText: lastUserText,
          hasProject: hasProject,
        );

    test('coffee shop topic yields menu + hours suggestions', () {
      final chips = run(
          topic: 'Build a simple coffee shop website with online menu');
      expect(chips, contains('Add a menu section with prices and photos'));
      expect(chips, contains('Show opening hours and location with a map'));
      expect(chips.length, lessThanOrEqualTo(8));
    });

    test('startup landing yields pricing + testimonials', () {
      final chips = run(topic: 'Startup landing page for a SaaS tool');
      expect(chips, contains('Add a pricing section with 3 tiers'));
      expect(chips, contains('Add customer testimonials'));
    });

    test('error state puts the fix chip first', () {
      final chips = run(hasError: true, topic: 'anything');
      expect(chips.first, 'Fix all console and preview errors');
    });

    test('after asking for dark mode, chip flips to light theme', () {
      final chips = run(lastUserText: 'add dark mode please');
      expect(chips, isNot(contains('Add a dark mode toggle')));
      expect(chips, contains('Switch back to a light theme'));
    });

    test('react projects get component advice, not sticky nav', () {
      final chips = run(framework: 'React', topic: 'dashboard app');
      expect(chips, contains('Extract repeating sections into components'));
      expect(chips, isNot(contains('Add a sticky navigation bar')));
    });

    test('existing sections are not re-suggested', () {
      final chips = run(
        topic: 'Startup landing',
        filePaths: const ['index.html', 'pricing.html', 'testimonials.html'],
      );
      expect(chips, isNot(contains('Add a pricing section with 3 tiers')));
      expect(chips, isNot(contains('Add customer testimonials')));
    });

    test('no project falls back to starter prompts', () {
      final chips = run(hasProject: false);
      expect(chips, contains('Build a modern landing page'));
      expect(chips.length, lessThanOrEqualTo(8));
    });

    test('one-file projects get the split suggestion', () {
      final chips = run(
        topic: 'anything',
        filePaths: const ['index.html', 'README.md'],
      );
      expect(chips, contains('Split CSS and JS into separate files'));
    });

    test('multi-file projects do not get the split suggestion', () {
      final chips = run(
        topic: 'anything',
        filePaths: const ['index.html', 'styles.css', 'README.md'],
      );
      expect(chips, isNot(contains('Split CSS and JS into separate files')));
    });

    test('never duplicates and respects the cap', () {
      final chips = run(topic: 'coffee shop landing page', hasError: true);
      expect(chips.toSet().length, chips.length);
      expect(chips.length, lessThanOrEqualTo(8));
    });
  });
}
