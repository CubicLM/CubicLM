import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/views/cubicweb/chat_export.dart';

void main() {
  group('transcriptToMarkdown', () {
    test('renders user and assistant turns with role headings', () {
      final md = transcriptToMarkdown([
        {'role': 'user', 'text': 'Add a dark mode toggle'},
        {'role': 'assistant', 'text': 'Done — toggle added.'},
      ]);
      expect(md, contains('# CubicWeb Builder conversation'));
      expect(md, contains('## 🧑 You'));
      expect(md, contains('Add a dark mode toggle'));
      expect(md, contains('## 🤖 Assistant'));
      expect(md, contains('Done — toggle added.'));
    });

    test('activity entries become a compact step list', () {
      final md = transcriptToMarkdown([
        {
          'role': 'activity',
          'text': '',
          'steps': [
            {'text': 'Scaffolded project', 'kind': 'done'},
            {'text': 'Wrote index.html', 'kind': 'file'},
          ],
        },
      ]);
      expect(md, contains('## Activity'));
      expect(md, contains('- Scaffolded project'));
      expect(md, contains('- Wrote index.html'));
    });

    test('empty messages are skipped, never emit blank sections', () {
      final md = transcriptToMarkdown([
        {'role': 'assistant', 'text': '   '},
        {'role': 'user', 'text': 'hello'},
      ]);
      expect(md, isNot(contains('## 🤖 Assistant')));
      expect(md, contains('hello'));
    });

    test('empty transcript still yields a valid document', () {
      final md = transcriptToMarkdown([]);
      expect(md.trim(), '# CubicWeb Builder conversation');
    });
  });
}
