import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/agent/agent_loop.dart';
import 'package:cubiclm/services/agent/agent_memory.dart';
import 'package:cubiclm/services/agent/agent_types.dart';
import 'package:cubiclm/services/diff/lcs_diff.dart';
import 'package:cubiclm/views/agent/diff_viewer.dart';

void main() {
  group('AgentLoop auto-compaction', () {
    test('oversized history is compacted before the LLM call', () async {
      List<Map<String, dynamic>>? captured;
      final history = [
        for (var i = 0; i < 12; i++)
          {
            'role': i.isEven ? 'user' : 'assistant',
            'content': 'turn $i ${'x' * 400}',
          },
      ];
      final loop = AgentLoop(
        memory: AgentMemory(),
        llmCall: (messages, _) async {
          captured = messages;
          return const AgentLlmResponse(text: 'done');
        },
        execTool: (_, __) async => const AgentToolOutcome(output: 'unused'),
      );

      await loop
          .run('new task',
              config: const AgentConfig(maxContextChars: 2500),
              history: history)
          .toList();

      expect(captured, isNotNull);
      expect(
        captured!.any((m) =>
            (m['content'] ?? '').toString().contains('Prior conversation summary')),
        isTrue,
        reason: 'old turns should be folded into a summary message',
      );
    });

    test('short history is left untouched', () async {
      List<Map<String, dynamic>>? captured;
      final loop = AgentLoop(
        memory: AgentMemory(),
        llmCall: (messages, _) async {
          captured = messages;
          return const AgentLlmResponse(text: 'done');
        },
        execTool: (_, __) async => const AgentToolOutcome(output: 'unused'),
      );
      await loop.run('hello').toList();
      expect(
        captured!.any((m) =>
            (m['content'] ?? '').toString().contains('Prior conversation summary')),
        isFalse,
      );
    });
  });

  group('pairDiffLines (side-by-side)', () {
    test('modified lines pair old with new, extras stay one-sided', () {
      final rows = pairDiffLines(const [
        DiffLine(
            type: DiffLineType.context,
            content: 'same',
            oldLine: 1,
            newLine: 1),
        DiffLine(type: DiffLineType.deletion, content: 'old a', oldLine: 2),
        DiffLine(type: DiffLineType.deletion, content: 'old b', oldLine: 3),
        DiffLine(type: DiffLineType.addition, content: 'new a', newLine: 2),
        DiffLine(type: DiffLineType.addition, content: 'new b', newLine: 3),
        DiffLine(type: DiffLineType.addition, content: 'new c', newLine: 4),
      ]);

      expect(rows.length, 4);
      expect(rows[0].oldLine!.content, 'same');
      expect(rows[0].newLine!.content, 'same');
      expect(rows[1].oldLine!.content, 'old a');
      expect(rows[1].newLine!.content, 'new a');
      expect(rows[2].oldLine!.content, 'old b');
      expect(rows[2].newLine!.content, 'new b');
      expect(rows[3].oldLine, isNull);
      expect(rows[3].newLine!.content, 'new c');
    });

    test('collapsed markers stay full-width rows', () {
      final rows = pairDiffLines(const [CollapsedMarker(12)]);
      expect(rows.single.isMarker, isTrue);
    });

    test('pure additions and pure deletions keep their own side', () {
      final rows = pairDiffLines(const [
        DiffLine(type: DiffLineType.addition, content: 'added', newLine: 1),
        DiffLine(type: DiffLineType.deletion, content: 'gone', oldLine: 9),
      ]);
      expect(rows[0].oldLine, isNull);
      expect(rows[0].newLine!.content, 'added');
      expect(rows[1].newLine, isNull);
      expect(rows[1].oldLine!.content, 'gone');
    });
  });
}
