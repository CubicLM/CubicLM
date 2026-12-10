import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/views/cubicweb/chat_activity_card.dart';

void main() {
  group('allUrlsInStep', () {
    test('collects deduped urls from text + detail in order', () {
      final urls = allUrlsInStep({
        'text': 'fetch_url · https://example.com/a and https://example.com/a',
        'detail': 'Source: https://example.com/a\nmore https://dart.dev/overview',
      });
      expect(urls, ['https://example.com/a', 'https://dart.dev/overview']);
    });

    test('empty steps yield empty', () {
      expect(allUrlsInStep({}), isEmpty);
      expect(allUrlsInStep({'text': 'plain text'}), isEmpty);
    });
  });

  group('hostOfUrl', () {
    test('strips www, lowercases, handles garbage', () {
      expect(hostOfUrl('https://www.w3schools.com/howto/x.asp'),
          'w3schools.com');
      expect(hostOfUrl('https://DEV.to/post'), 'dev.to');
      expect(hostOfUrl('not a url'), 'not a url');
    });
  });

  group('faviconUrlOf', () {
    test('builds google favicons url with host + size', () {
      expect(
          faviconUrlOf('https://www.w3schools.com/howto/x'),
          'https://www.google.com/s2/favicons?domain=www.w3schools.com&sz=64');
    });
  });

  group('sumStepDiffs', () {
    test('sums only this card steps (not globals)', () {
      final d = sumStepDiffs([
        {'kind': 'file', 'text': 'a', 'ins': '10', 'del': '2'},
        {'kind': 'file', 'text': 'b', 'ins': '5'},
        {'kind': 'thinking', 'text': 'c'},
        {'kind': 'file', 'text': 'd', 'del': '3', 'ins': 'x'},
      ]);
      expect(d.ins, 15);
      expect(d.del, 5);
    });

    test('empty yields zeros', () {
      final d = sumStepDiffs(const []);
      expect(d.ins, 0);
      expect(d.del, 0);
    });
  });
}
