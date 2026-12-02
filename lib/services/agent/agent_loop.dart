/// CubicLM Agentic Workspace — the general-purpose agent event loop.
///
/// Runs: prompt → LLM → (tool calls → execute → results) × N → done.
/// The LLM call and tool execution are injected callbacks so the loop stays
/// UI- and service-free (unit-testable with fakes). The [AgentRunner]
/// wires in the real Cloud/Inference services + ToolRegistry.
///
/// Pure Dart — no Flutter dependencies.
library;

import 'agent_memory.dart';
import 'agent_types.dart';

/// LLM call: given budgeted messages + optional system prompt, return text
/// plus any requested tool calls.
typedef AgentLlmCall = Future<AgentLlmResponse> Function(
  List<Map<String, dynamic>> messages,
  String? systemPrompt,
);

/// Tool execution: run one named tool, never throws (errors → outcome).
typedef AgentToolExec = Future<AgentToolOutcome> Function(
  String name,
  Map<String, dynamic> args,
);

/// Cancellation probe: return true to stop after the current step.
typedef AgentCancelCheck = bool Function();

/// General agent loop.
class AgentLoop {
  final AgentMemory memory;
  final AgentLlmCall llmCall;
  final AgentToolExec execTool;
  final AgentCancelCheck? isCancelled;

  AgentLoop({
    required this.memory,
    required this.llmCall,
    required this.execTool,
    this.isCancelled,
  });

  /// Run the loop for [prompt], yielding trace events.
  Stream<AgentEvent> run(
    String prompt, {
    AgentConfig config = const AgentConfig(),
    String? systemPrompt,
    List<Map<String, dynamic>>? history,
  }) async* {
    final sessionId = 'agent_${DateTime.now().microsecondsSinceEpoch}';
    memory.startSession(sessionId);
    if (history != null) {
      for (final h in history) {
        final role = (h['role'] ?? 'user').toString();
        if (role != 'user' && role != 'assistant') continue;
        final content = (h['content'] ?? '').toString();
        if (content.trim().isEmpty) continue;
        memory.addMessage(sessionId, role, content);
      }
    }
    memory.addMessage(sessionId, 'user', prompt);

    final effectiveSystem = _composeSystem(systemPrompt, config.systemPrompt);

    for (var i = 0; i < config.maxIterations; i++) {
      if (isCancelled?.call() ?? false) {
        yield AgentEvent.cancelled();
        return;
      }

      final context = memory.getContext(sessionId,
          maxChars: config.maxContextChars);

      AgentLlmResponse response;
      try {
        response = await llmCall(context, effectiveSystem);
      } catch (e) {
        yield AgentEvent.error('LLM call failed: $e');
        return;
      }

      // Thinking-aloud blocks render as reasoning (display-only, like the
      // reference app's ReasoningSummary — never stored in memory).
      if (response.reasoning.isNotEmpty) {
        yield AgentEvent.reasoning(response.reasoning);
      }

      if (response.text.isNotEmpty || response.toolCalls.isNotEmpty) {
        // One assistant turn: visible text plus the tool calls it asked
        // for. Cloud providers require these calls to precede their
        // matching `tool` results in the next request.
        memory.addAssistant(
          sessionId,
          response.text,
          toolCalls: response.toolCalls,
        );
        if (response.text.isNotEmpty) {
          yield AgentEvent.text(response.text);
        }
      }

      if (!response.wantsTools) {
        yield AgentEvent.complete();
        return;
      }

      for (final call in response.toolCalls) {
        if (isCancelled?.call() ?? false) {
          yield AgentEvent.cancelled();
          return;
        }
        yield AgentEvent.toolStarted(call.name);
        AgentToolOutcome outcome;
        try {
          outcome = await execTool(call.name, call.args);
        } catch (e) {
          outcome = AgentToolOutcome(output: 'Error: $e', success: false);
        }
        memory.addToolResult(
          sessionId,
          call.id,
          call.name,
          outcome.output,
          maxChars: config.maxCharsPerToolResult,
        );
        yield AgentEvent.toolCompleted(
          call.name,
          argsPreview: _argsPreview(call.args),
          output: _outputPreview(outcome.output),
          success: outcome.success,
          outputChars: outcome.output.length,
          modifiedFiles: outcome.modifiedFiles,
        );
      }
    }

    yield AgentEvent.complete(maxIterations: true);
  }

  static String? _composeSystem(String? a, String? b) {
    final parts = [a, b]
        .where((s) => s != null && s.trim().isNotEmpty)
        .cast<String>()
        .toList();
    if (parts.isEmpty) return null;
    return parts.join('\n\n');
  }

  /// Display-safe first argument (path/command/query) for tool cards.
  static String _argsPreview(Map<String, dynamic> args) {
    for (final key in ['path', 'file_path', 'command', 'query', 'url']) {
      final v = args[key];
      if (v is String && v.trim().isNotEmpty) {
        final s = v.trim().replaceAll('\n', ' ');
        return s.length > 120 ? '${s.substring(0, 120)}…' : s;
      }
    }
    return '';
  }

  /// Truncated tool output for transcript cards (full text goes to memory).
  static String _outputPreview(String output) =>
      output.length <= 4000 ? output : '${output.substring(0, 4000)}…';
}
