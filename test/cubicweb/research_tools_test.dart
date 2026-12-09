import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/tools/tool_interface.dart';
import 'package:cubiclm/services/tools/web_tools.dart';
import 'package:cubiclm/views/cubicweb/chat_activity_card.dart';

void main() {
  group('parseDuckResults', () {
    const html = '''
<a rel="nofollow" class="result__a" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fexample.com%2Fdocs">Example Docs</a>
<a class="result__snippet">Useful snippet</a>
<a rel="nofollow" class="result__a" href="https://dart.dev/overview">Dart Overview</a>
<a class="result__snippet">Dart language</a>
''';

    test('parses titles, unwraps uddg, pairs snippets', () {
      final hits = parseDuckResults(html, 5);
      expect(hits.length, 2);
      expect(hits[0].url, 'https://example.com/docs');
      expect(hits[0].title, 'Example Docs');
      expect(hits[0].snippet, 'Useful snippet');
      expect(hits[1].url, 'https://dart.dev/overview');
    });

    test('caps at maxResults, tolerates empty', () {
      expect(parseDuckResults(html, 1).length, 1);
      expect(parseDuckResults('', 5), isEmpty);
      expect(parseDuckResults('<p>nothing</p>', 5), isEmpty);
    });
  });

  group('stripHtmlToText', () {
    test('removes scripts/styles/tags, collapses whitespace', () {
      final out = stripHtmlToText(
          '<html><head><style>x{}</style><script>evil()</script></head>'
          '<body><h1>Title</h1><p>Hello   <b>world</b></p></body></html>');
      expect(out, contains('Title'));
      expect(out, contains('Hello world'));
      expect(out, isNot(contains('evil')));
      expect(out, isNot(contains('<')));
    });
  });

  group('firstUrlInStep', () {
    test('finds URL in text then detail', () {
      expect(
          firstUrlInStep({'text': 'fetch_url · https://example.com/a'}),
          'https://example.com/a');
      expect(
          firstUrlInStep({'text': 'web_search', 'detail': 'see https://dart.dev/x now'}),
          'https://dart.dev/x');
      expect(firstUrlInStep({'text': 'no url here'}), isNull);
      expect(firstUrlInStep({}), isNull);
    });
  });

  group('web tools execute (offline-safe)', () {
    test('WebSearchTool rejects empty query without network', () async {
      final r = await WebSearchTool().execute(
        {'query': ''},
        ToolContext(workspacePath: '', approve: (_, __) async => true),
      );
      expect(r.success, isFalse);
    });

    test('FetchUrlTool rejects non-http URLs without network', () async {
      final r = await FetchUrlTool().execute(
        {'url': 'ftp://example.com/x'},
        ToolContext(workspacePath: '', approve: (_, __) async => true),
      );
      expect(r.success, isFalse);
    });
  });
}
