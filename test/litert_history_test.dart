import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/inference_litert.dart';

Map<String, String> u(String c) => {'role': 'user', 'content': c};
Map<String, String> a(String c) => {'role': 'assistant', 'content': c};

void main() {
  group('normalizeLiteRtHistory', () {
    test('alternating history passes through', () {
      final out = normalizeLiteRtHistory([u('hi'), a('hello'), u('again'), a('sure')]);
      expect(out.map((e) => (e.isUser, e.content)).toList(), [
        (true, 'hi'),
        (false, 'hello'),
        (true, 'again'),
        (false, 'sure'),
      ]);
    });

    test('leading assistant turns are dropped (window cut mid-conversation)', () {
      final out = normalizeLiteRtHistory([a('stale'), a('reply'), u('q'), a('ans')]);
      expect(out.map((e) => e.content).toList(), ['q', 'ans']);
    });

    test('consecutive same-role turns merge', () {
      final out = normalizeLiteRtHistory(
          [u('one'), u('two'), a('three'), a('four'), u('five'), a('six')]);
      expect(out.map((e) => (e.isUser, e.content)).toList(), [
        (true, 'one\n\ntwo'),
        (false, 'three\n\nfour'),
        (true, 'five'),
        (false, 'six'),
      ]);
    });

    test('trailing user turns are dropped (send appends a new user turn)', () {
      final out = normalizeLiteRtHistory([u('q1'), a('a1'), u('unanswered')]);
      expect(out.map((e) => e.content).toList(), ['q1', 'a1']);
    });

    test('empty and whitespace contents are skipped', () {
      final out = normalizeLiteRtHistory(
          [u('  '), u('real'), a(''), a('answer'), u('next'), a('done')]);
      expect(out.map((e) => e.content).toList(), ['real', 'answer', 'next', 'done']);
    });

    test('all-assistant history normalizes to empty', () {
      expect(normalizeLiteRtHistory([a('x'), a('y')]), isEmpty);
    });

    test('non-assistant roles map to user (existing builder semantics)', () {
      final out = normalizeLiteRtHistory([
        {'role': 'system', 'content': 'sys'},
        a('ans'),
      ]);
      expect(out.first.isUser, isTrue);
      expect(out.first.content, 'sys');
    });
  });
}
