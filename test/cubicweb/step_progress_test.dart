import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/controllers/agent_controller.dart';

void main() {
  group('progressLine', () {
    test('phase + elapsed, no excuse wording', () {
      expect(progressLine(phase: 'Writing project…', elapsedSec: 42),
          'Writing project · 42s');
      expect(progressLine(elapsedSec: 0), 'Working · 0s');
      expect(progressLine(phase: '  ', elapsedSec: 7), 'Working · 7s');
    });

    test('never contains the banned filler phrase', () {
      for (final p in [null, '', 'Planning', 'Writing fix…']) {
        expect(progressLine(phase: p, elapsedSec: 99),
            isNot(contains('waiting on the model')));
        expect(progressLine(phase: p, elapsedSec: 99),
            isNot(contains('Still working')));
      }
    });
  });

  group('formatElapsedMs', () {
    test('seconds / minutes / hours buckets', () {
      final now = DateTime.now().millisecondsSinceEpoch;
      expect(formatElapsedMs('$now'), '0s');
      expect(formatElapsedMs('${now - 45000}'), '45s');
      expect(formatElapsedMs('${now - 125000}'), '2m 05s');
      expect(formatElapsedMs('${now - 3720000}'), '1h 02m');
    });

    test('garbage yields a moment', () {
      expect(formatElapsedMs(null), 'a moment');
      expect(formatElapsedMs('abc'), 'a moment');
      expect(formatElapsedMs(''), 'a moment');
    });
  });

  group('fileDiffBody + stepWorking upsert', () {
    test('diff body is set-based +/- only', () {
      final c = AgentController();
      final body = c.fileDiffBody('a\nb\nc', 'a\nx\nc\ny');
      expect(body.split('\n'), contains('- b'));
      expect(body.split('\n'), contains('+ x'));
      expect(body.split('\n'), contains('+ y'));
      expect(body.split('\n'), isNot(contains('- a')));
      expect(body.split('\n'), isNot(contains('+ a')));
    });

    test('working upserts into ONE row, then finishes as phase', () {
      final c = AgentController();
      c.stepWorking('Writing project · 12s');
      c.stepWorking('Writing project · 24s');
      c.stepWorking('Writing project · 36s');
      final working =
          c.buildSteps.where((s) => s['kind'] == 'working').toList();
      expect(working.length, 1, reason: 'heartbeat must not spam rows');
      expect(working.single['text'], 'Writing project · 36s');

      c.step('file', 'Writing index.html…', path: 'index.html');
      expect(c.buildSteps.where((s) => s['kind'] == 'working').length, 0);
      expect(
          c.buildSteps.firstWhere((s) => s['kind'] == 'phase')['text'],
          startsWith('Worked for'));
      // file step carries path for tap-to-open
      final file =
          c.buildSteps.firstWhere((s) => s['kind'] == 'file');
      expect(file['path'], 'index.html');
    });
  });
}
