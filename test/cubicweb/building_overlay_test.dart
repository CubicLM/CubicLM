import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/views/agent_ide_view.dart';
import 'package:cubiclm/views/cubicweb/chat_activity_card.dart';

void main() {
  group('buildingPercent', () {
    test('starts low with no steps', () {
      expect(buildingPercent(const [], null), 8);
    });

    test('thinking lifts it slightly', () {
      final p = buildingPercent([
        {'kind': 'thinking', 'text': 'Planning…'},
      ], null);
      expect(p, 15);
    });

    test('file steps advance it but cap at 62 before install', () {
      final steps = [
        for (var i = 0; i < 20; i++)
          {'kind': 'file', 'text': 'Writing f$i.dart…'},
      ];
      expect(buildingPercent(steps, null), 62);
    });

    test('install/serve keywords raise the floor', () {
      final install = buildingPercent([
        {'kind': 'file', 'text': 'Writing package.json…'},
      ], 'Installing dependencies (npm)…');
      expect(install, greaterThanOrEqualTo(70));

      final serving = buildingPercent(const [], 'Preview live at localhost');
      expect(serving, greaterThanOrEqualTo(90));
    });

    test('stays below 100 until a done step, then 100', () {
      expect(buildingPercent([
        {'kind': 'file', 'text': 'Writing index.html…'},
      ], 'ready'), lessThan(100));
      expect(buildingPercent([
        {'kind': 'done', 'text': 'Built 3 files — preview live.'},
      ], null), 100);
    });

    test('monotonic as steps accumulate', () {
      final stages = [
        <Map<String, String>>[],
        [
          {'kind': 'thinking', 'text': 'Planning…'}
        ],
        [
          {'kind': 'thinking', 'text': 'Planning…'},
          {'kind': 'file', 'text': 'Writing a…'},
          {'kind': 'file', 'text': 'Writing b…'},
        ],
        [
          {'kind': 'thinking', 'text': 'Planning…'},
          {'kind': 'file', 'text': 'Writing a…'},
          {'kind': 'file', 'text': 'Writing b…'},
          {'kind': 'terminal', 'text': 'npm install…'},
        ],
      ];
      var prev = -1;
      for (final s in stages) {
        final p = buildingPercent(s, null);
        expect(p, greaterThanOrEqualTo(prev));
        prev = p;
      }
    });
  });

  group('formatElapsed', () {
    test('formats M:SS and H:MM:SS', () {
      expect(formatElapsed(Duration.zero), '0:00');
      expect(formatElapsed(const Duration(seconds: 65)), '1:05');
      expect(formatElapsed(const Duration(minutes: 9, seconds: 5)), '9:05');
      expect(formatElapsed(const Duration(hours: 1, minutes: 2, seconds: 3)),
          '1:02:03');
    });

    test('negative clamps to zero', () {
      expect(formatElapsed(const Duration(seconds: -5)), '0:00');
    });
  });

  group('formatStepSpan', () {
    test('spans first to last stamp', () {
      final t0 = DateTime(2026, 1, 2, 3, 0, 0).millisecondsSinceEpoch;
      expect(
          formatStepSpan([
            {'kind': 'thinking', 'text': 'a', 'ms': '$t0'},
            {'kind': 'file', 'text': 'b', 'ms': '${t0 + 65000}'},
          ]),
          '1:05');
    });

    test('empty/single/equal stamps yield empty', () {
      expect(formatStepSpan(const []), '');
      expect(formatStepSpan([
        {'kind': 'done', 'text': 'x', 'ms': '1000'}
      ]), '');
      expect(formatStepSpan([
        {'kind': 'thinking', 'text': 'a', 'ms': '1000'},
        {'kind': 'done', 'text': 'b', 'ms': '1000'},
      ]), '');
    });
  });

  group('formatStepTime', () {
    test('formats epoch ms as HH:MM:SS', () {
      final ms = DateTime(2026, 1, 2, 3, 4, 5).millisecondsSinceEpoch;
      expect(formatStepTime('$ms'), '03:04:05');
    });

    test('empty/garbage yields empty string', () {
      expect(formatStepTime(null), '');
      expect(formatStepTime(''), '');
      expect(formatStepTime('abc'), '');
    });
  });
}
