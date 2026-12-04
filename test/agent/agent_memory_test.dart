import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/agent/agent_memory.dart';
import 'package:cubiclm/services/agent/agent_types.dart';

void main() {
  group('AgentMemory', () {
    test('empty session yields empty context', () {
      final mem = AgentMemory();
      expect(mem.getContext('nope'), isEmpty);
      expect(mem.messageCount('nope'), 0);
    });

    test('messages round-trip in order', () {
      final mem = AgentMemory()..startSession('s');
      mem.addMessage('s', 'user', 'do the thing');
      mem.addMessage('s', 'assistant', 'on it');
      final ctx = mem.getContext('s');
      expect(ctx.length, 2);
      expect(ctx.first['role'], 'user');
      expect(ctx.last['content'], 'on it');
    });

    test('budget keeps the first task plus newest', () {
      final mem = AgentMemory()..startSession('s');
      mem.addMessage('s', 'user', 'TASK');
      mem.addMessage('s', 'assistant', 'x' * 100);
      mem.addMessage('s', 'assistant', 'y' * 100);
      final ctx = mem.getContext('s', maxChars: 110);
      expect(ctx.first['content'], 'TASK');
      expect(ctx.last['content'], 'y' * 100);
    });

    test('tool results are capped and keep the tool role', () {
      final mem = AgentMemory()..startSession('s');
      mem.addMessage('s', 'user', 'go');
      mem.addAssistant('s', '', toolCalls: const [
        AgentToolCall(id: 'call_1', name: 'read_file', args: {'path': 'a'}),
      ]);
      mem.addToolResult('s', 'call_1', 'read_file', 'z' * 50,
          maxChars: 10);
      final ctx = mem.getContext('s');
      expect(ctx.last['role'], 'tool');
      expect(ctx.last['tool_call_id'], 'call_1');
      expect(ctx.last['content']!, contains('…(truncated)'));
      // The assistant turn carries the matching tool_calls payload.
      final assistant = ctx[ctx.length - 2];
      expect(assistant['role'], 'assistant');
      final calls = (assistant['tool_calls'] as List).cast<Map>();
      expect(calls.single['id'], 'call_1');
      expect((calls.single['function'] as Map)['name'], 'read_file');
    });

    test('trimming never leaves an orphaned tool result', () {
      final mem = AgentMemory()..startSession('s');
      mem.addMessage('s', 'user', 'TASK');
      mem.addAssistant('s', '', toolCalls: const [
        AgentToolCall(id: 'call_1', name: 'read_file', args: {}),
      ]);
      mem.addToolResult('s', 'call_1', 'read_file', 'x' * 200);
      // Budget fits the tool result but not the assistant turn.
      final ctx = mem.getContext('s', maxChars: 120);
      expect(ctx.first['role'], 'user');
      for (var i = 0; i < ctx.length; i++) {
        if (ctx[i]['role'] != 'tool') continue;
        final id = ctx[i]['tool_call_id'];
        final owner = ctx
            .take(i)
            .where((m) => m['role'] == 'assistant')
            .any((m) => ((m['tool_calls'] as List?) ?? const [])
                .any((c) => c is Map && c['id'] == id));
        expect(owner, isTrue, reason: 'tool result $id has no owner');
      }
    });

    test('clearSession drops everything', () {
      final mem = AgentMemory()..startSession('s');
      mem.addMessage('s', 'user', 'hi');
      mem.clearSession('s');
      expect(mem.messageCount('s'), 0);
    });

    test('compactMemory keeps tool_calls paired with tool results', () {
      final mem = AgentMemory()..startSession('s');
      mem.addMessage('s', 'user', 'TASK');
      for (var i = 0; i < 4; i++) {
        mem.addMessage('s', 'user', 'step $i');
        mem.addMessage('s', 'assistant', 'reply $i');
      }
      mem.addAssistant('s', '', toolCalls: const [
        AgentToolCall(id: 'c_last', name: 'read_file', args: {'path': 'a'}),
      ]);
      mem.addToolResult('s', 'c_last', 'read_file', 'ok');

      mem.compactMemory('s');
      final ctx = mem.getContext('s');
      expect(ctx.first['content'], 'TASK');
      expect(ctx.any((m) => (m['content'] ?? '').toString().contains('[Prior conversation summary]')), isTrue);
      for (var i = 0; i < ctx.length; i++) {
        if (ctx[i]['role'] != 'tool') continue;
        final id = ctx[i]['tool_call_id'];
        final hasOwner = ctx
            .take(i)
            .where((m) => m['role'] == 'assistant')
            .any((m) => ((m['tool_calls'] as List?) ?? const [])
                .any((c) => c is Map && c['id'] == id));
        expect(hasOwner, isTrue);
      }
    });

    test('summarizeChatHistory condenses older turns', () {
      final turns = [
        {'role': 'user', 'content': 'u1'},
        {'role': 'assistant', 'content': 'a1'},
        {'role': 'user', 'content': 'u2'},
        {'role': 'assistant', 'content': 'a2'},
        {'role': 'user', 'content': 'u3'},
        {'role': 'assistant', 'content': 'a3'},
      ];
      final out = AgentMemory.summarizeChatHistory(turns, keepLast: 2);
      expect(out.length, 3);
      expect(out.first['content'], contains('[Compacted earlier turns]'));
      expect(out[1]['content'], 'u3');
      expect(out[2]['content'], 'a3');
    });
  });
}
