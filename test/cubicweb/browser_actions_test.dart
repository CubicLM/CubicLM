import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/runtime/browser_actions.dart';

void main() {
  group('parseBrowserActionsFromRaw', () {
    test('parses fenced JSON with actions', () {
      const raw =
          '{"ok":false,"issues":["menu broken"],"actions":[{"kind":"click","target":"button.menu"},{"kind":"type","target":"input[name=email]","text":"a@b.c"},{"kind":"submit"},{"kind":"scroll","target":"bottom"}]}';
      final acts = parseBrowserActionsFromRaw(raw);
      expect(acts.length, 4);
      expect(acts[0].kind, 'click');
      expect(acts[1].kind, 'type');
      expect(acts[1].text, 'a@b.c');
      expect(acts[2].target, 'form');
      expect(acts[3].kind, 'scroll');
    });

    test('drops unknown kinds and unsafe targets at exec, caps at 4', () {
      const raw =
          '{"actions":[{"kind":"navigate","target":"https://x.com"},{"kind":"click","target":"a"},{"kind":"click","target":"b"},{"kind":"click","target":"c"},{"kind":"click","target":"d"},{"kind":"click","target":"e"}]}';
      final acts = parseBrowserActionsFromRaw(raw);
      expect(acts.length, 4);
      expect(acts.every((a) => a.kind == 'click'), isTrue);
    });

    test('garbage yields empty', () {
      expect(parseBrowserActionsFromRaw('no json here'), isEmpty);
      expect(parseBrowserActionsFromRaw('{"ok":true}'), isEmpty);
      expect(parseBrowserActionsFromRaw(''), isEmpty);
    });
  });

  group('browserActionTargetSafe', () {
    test('allows normal selectors/text queries', () {
      expect(browserActionTargetSafe('button.submit'), isTrue);
      expect(browserActionTargetSafe('input[name=email]'), isTrue);
      expect(browserActionTargetSafe('bottom'), isTrue);
    });

    test('blocks injection / navigation payloads', () {
      expect(browserActionTargetSafe('javascript:alert(1)'), isFalse);
      expect(browserActionTargetSafe('<script>alert(1)</script>'), isFalse);
      expect(browserActionTargetSafe('eval(document)'), isFalse);
      expect(browserActionTargetSafe(''), isFalse);
    });
  });

  group('buildBrowserActionJs', () {
    test('click falls back to visible-text search', () {
      final js = buildBrowserActionJs(
          const BrowserAction('click', 'Submit Form'));
      expect(js, contains('querySelector'));
      expect(js, contains('Submit Form'));
      expect(js, contains('.click()'));
      expect(js, isNot(contains('location')));
    });

    test('type uses native setter + input/change events', () {
      final js = buildBrowserActionJs(
          const BrowserAction('type', 'input[name=email]', 'a@b.c'));
      expect(js, contains('a@b.c'));
      expect(js, contains("'input'"));
      expect(js, contains("'change'"));
    });

    test('escapes quotes/backslashes in user text', () {
      final js = buildBrowserActionJs(
          const BrowserAction('type', '#x', 'a"b\\c\nd'));
      expect(js, contains(r'a\"b\\c\nd'));
    });

    test('submit prefers requestSubmit', () {
      final js = buildBrowserActionJs(const BrowserAction('submit', 'form'));
      expect(js, contains('requestSubmit'));
    });

    test('scroll bottom/top/selection', () {
      expect(buildBrowserActionJs(const BrowserAction('scroll', 'bottom')),
          contains('scrollHeight'));
      expect(buildBrowserActionJs(const BrowserAction('scroll', 'top')),
          contains('scrollTo(0,0)'));
      expect(
          buildBrowserActionJs(const BrowserAction('scroll', '#footer')),
          contains('scrollIntoView'));
    });
  });
}
