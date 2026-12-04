import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/agent/agent_loop.dart';
import 'package:cubiclm/services/agent/agent_memory.dart';
import 'package:cubiclm/services/agent/agent_types.dart';

void main() {
  group('AgentLoop post-edit verification', () {
    test('check runs after edits and feeds the report to the next LLM call',
        () async {
      final seen = <List<Map<String, dynamic>>>[];
      final checked = <String>[];
      var calls = 0;
      final loop = AgentLoop(
        memory: AgentMemory(),
        llmCall: (messages, _) async {
          seen.add(messages);
          calls++;
          if (calls == 1) {
            return const AgentLlmResponse(toolCalls: [
              AgentToolCall(id: 'c1', name: 'write_file', args: {}),
            ]);
          }
          return const AgentLlmResponse(text: 'done');
        },
        execTool: (_, __) async =>
            const AgentToolOutcome(output: 'ok', modifiedFiles: ['app.js']),
        turnCheck: (files) async {
          checked.addAll(files);
          return const AgentTurnCheckResult(output: 'SyntaxError in app.js');
        },
      );

      final events = await loop.run('fix it').toList();

      expect(checked, ['app.js']);
      expect(
        events.map((e) => e.kind),
        contains(AgentEventKind.toolCompleted),
      );
      final checkEvent =
          events.firstWhere((e) => e.toolName == 'auto_check');
      expect(checkEvent.success, isFalse);
      expect(checkEvent.output, contains('SyntaxError'));

      // Second LLM call sees the verification report as a user message.
      final second = seen[1];
      expect(
        second.any((m) =>
            m['role'] == 'user' &&
            (m['content'] ?? '').toString().contains('SyntaxError')),
        isTrue,
      );
    });

    test('no check when nothing was modified', () async {
      var checks = 0;
      final loop = AgentLoop(
        memory: AgentMemory(),
        llmCall: (_, __) async => const AgentLlmResponse(toolCalls: [
          AgentToolCall(id: 'c1', name: 'read_file', args: {}),
          AgentToolCall(id: 'c2', name: 'done', args: {}),
        ]),
        execTool: (_, __) async => const AgentToolOutcome(output: 'ok'),
        turnCheck: (_) async {
          checks++;
          return null;
        },
      );
      await loop
          .run('read', config: const AgentConfig(maxIterations: 2))
          .toList();
      expect(checks, 0);
    });

    test('a clean report does not add memory or events', () async {
      var calls = 0;
      final loop = AgentLoop(
        memory: AgentMemory(),
        llmCall: (_, __) async {
          calls++;
          if (calls == 1) {
            return const AgentLlmResponse(toolCalls: [
              AgentToolCall(id: 'c1', name: 'write_file', args: {}),
            ]);
          }
          return const AgentLlmResponse(text: 'done');
        },
        execTool: (_, __) async =>
            const AgentToolOutcome(output: 'ok', modifiedFiles: ['a.py']),
        turnCheck: (_) async => null,
      );
      final events = await loop.run('go').toList();
      expect(events.any((e) => e.toolName == 'auto_check'), isFalse);
      expect(calls, 2);
    });

    test('unfinished syntax errors trigger bounded self-correction rounds',
        () async {
      var calls = 0;
      final loop = AgentLoop(
        memory: AgentMemory(),
        llmCall: (_, __) async {
          calls++;
          if (calls == 1) {
            return const AgentLlmResponse(toolCalls: [
              AgentToolCall(id: 'c1', name: 'write_file', args: {}),
            ]);
          }
          return AgentLlmResponse(text: 'attempt $calls');
        },
        execTool: (_, __) async =>
            const AgentToolOutcome(output: 'ok', modifiedFiles: ['app.js']),
        turnCheck: (_) async =>
            const AgentTurnCheckResult(output: 'SyntaxError'),
      );

      final events = await loop
          .run('go', config: const AgentConfig(maxIterations: 10))
          .toList();

      // 1 tool turn + 2 re-prompts + the final answer.
      expect(calls, 4);
      expect(events.last.kind, AgentEventKind.complete);
      expect(events.last.maxIterations, isFalse);
    });

    test('a clean re-check lets the run finish without extra prompts',
        () async {
      var calls = 0;
      var checks = 0;
      final loop = AgentLoop(
        memory: AgentMemory(),
        llmCall: (_, __) async {
          calls++;
          if (calls <= 2) {
            return AgentLlmResponse(toolCalls: [
              AgentToolCall(id: 'c$calls', name: 'write_file', args: {}),
            ]);
          }
          return const AgentLlmResponse(text: 'done');
        },
        execTool: (_, __) async =>
            const AgentToolOutcome(output: 'ok', modifiedFiles: ['app.js']),
        turnCheck: (_) async {
          checks++;
          return checks == 1
              ? const AgentTurnCheckResult(output: 'SyntaxError')
              : const AgentTurnCheckResult(output: '', success: true);
        },
      );

      await loop.run('go').toList();
      expect(calls, 3);
      expect(checks, 2);
    });
  });
}
