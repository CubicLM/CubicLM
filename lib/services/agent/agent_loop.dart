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

/// Result of the automatic post-edit check.
class AgentTurnCheckResult {
  /// Compact report the model receives (only when not clean).
  final String output;

  /// True when the changed files are valid; false when the model must fix.
  final bool success;

  const AgentTurnCheckResult({required this.output, this.success = false});
}

/// Post-edit verification hook: receives the files changed in this turn.
/// Return null when everything is clean or nothing was checkable.
typedef AgentTurnCheck = Future<AgentTurnCheckResult?> Function(
  List<String> modifiedFiles,
);

/// Cancellation probe: return true to stop after the current step.
typedef AgentCancelCheck = bool Function();

/// General agent loop.
class AgentLoop {
  final AgentMemory memory;
  final AgentLlmCall llmCall;
  final AgentToolExec execTool;
  final AgentCancelCheck? isCancelled;

  /// Optional post-edit check (syntax/lint). When it reports problems the
  /// report is appended to memory and the model gets a chance to fix them.
  final AgentTurnCheck? turnCheck;

  AgentLoop({
    required this.memory,
    required this.llmCall,
    required this.execTool,
    this.isCancelled,
    this.turnCheck,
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

    var checkPending = false;
    var autoFixRounds = 0;

    for (var i = 0; i < config.maxIterations; i++) {
      if (isCancelled?.call() ?? false) {
        yield AgentEvent.cancelled();
        return;
      }

      if (memory.messageCount(sessionId) >= 24) {
        memory.compactMemory(sessionId);
      }

      var context = memory.getContext(sessionId,
          maxChars: config.maxContextChars);

      // Long sessions: compact older turns before the window overflows.
      // The summary is template-built (no extra LLM call, works offline),
      // and the cut never splits an assistant tool-call from its results.
      if (_contextChars(context) > (config.maxContextChars * 0.85).round()) {
        memory.compactMemory(sessionId);
        context = memory.getContext(sessionId,
            maxChars: config.maxContextChars);
      }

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
        // A syntax check already flagged problems: give the model two
        // chances to fix them before letting the run finish. The flag is
        // only cleared by a later clean check (or a new tool turn), so a
        // text-only reply does not silently dismiss the errors.
        if (checkPending && autoFixRounds < 2) {
          autoFixRounds++;
          memory.addMessage(
            sessionId,
            'user',
            'The automatic syntax check still reports problems in the files '
            'you changed. Fix them now, then re-run the check.',
          );
          continue;
        }
        yield AgentEvent.complete();
        return;
      }

      final modified = <String>{};
      for (final call in response.toolCalls) {
        if (isCancelled?.call() ?? false) {
          yield AgentEvent.cancelled();
          return;
        }
        yield AgentEvent.toolStarted(call.name,
            argsPreview: _argsPreview(call.args));
        AgentToolOutcome outcome;
        try {
          outcome = await execTool(call.name, call.args);
        } catch (e) {
          outcome = AgentToolOutcome(output: 'Error: $e', success: false);
        }
        modified.addAll(outcome.modifiedFiles);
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

      // Post-edit verification: syntax-check the files this turn changed and
      // feed failures back into the conversation (self-correction loop).
      if (turnCheck != null && modified.isNotEmpty) {
        AgentTurnCheckResult? check;
        try {
          check = await turnCheck!(modified.toList());
        } catch (_) {
          check = null;
        }
        if (check != null) {
          checkPending = !check.success;
          if (check.output.trim().isNotEmpty) {
            memory.addMessage(
              sessionId,
              'user',
              '[Automatic syntax check]\n${check.output}',
            );
            yield AgentEvent.toolCompleted(
              'auto_check',
              argsPreview: modified.take(3).join(', '),
              output: check.output,
              success: check.success,
              outputChars: check.output.length,
            );
          }
        }
      }
    }

    yield AgentEvent.complete(maxIterations: true);
  }

  /// Approximate character cost of the outgoing request messages.
  static int _contextChars(List<Map<String, dynamic>> messages) {
    var total = 0;
    for (final m in messages) {
      total += (m['content'] ?? '').toString().length;
    }
    return total;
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
