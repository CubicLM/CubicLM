import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/views/chat/streaming_markdown.dart';

void main() {
  group('splitStreamingMarkdown', () {
    test('no paragraph boundary: whole answer is the tail', () {
      final answer = 'hello world ' * 40; // >200 chars, no blank line
      final split = splitStreamingMarkdown(answer);
      expect(split.completed, isEmpty);
      expect(split.tail, answer);
    });

    test('splits at the last paragraph boundary', () {
      final p1 = 'a' * 260;
      final p2 = 'b' * 120;
      final answer = '$p1\n\n$p2\n\n${'c' * 40}';
      final split = splitStreamingMarkdown(answer);
      expect(split.completed, '$p1\n\n$p2\n\n');
      expect(split.tail, 'c' * 40);
    });

    test('boundary inside an open fence is rejected', () {
      final answer = '${'a' * 150}```dart\n${'c' * 120}\n\n${'d' * 30}';
      final split = splitStreamingMarkdown(answer);
      expect(split.completed, isEmpty);
      expect(split.tail, answer);
    });

    test('boundary after a closed fence splits fine', () {
      final fence = '```\n${'c' * 260}\n```';
      final answer = '$fence\n\n${'t' * 30}';
      final split = splitStreamingMarkdown(answer);
      expect(split.completed, '$fence\n\n');
      expect(split.tail, 't' * 30);
    });

    test('completed prefix below minimum does not split', () {
      final answer = '${'a' * 50}\n\n${'b' * 300}';
      final split = splitStreamingMarkdown(answer);
      expect(split.completed, isEmpty);
      expect(split.tail, answer);
    });

    test('short answers never split', () {
      const answer = 'short para\n\nanother short para';
      final split = splitStreamingMarkdown(answer);
      expect(split.completed, isEmpty);
      expect(split.tail, answer);
    });
  });
}
