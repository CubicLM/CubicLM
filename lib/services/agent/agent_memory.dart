/// CubicLM Agentic Workspace — conversation memory + context budgeting.
///
/// Keeps per-session messages and builds a char-budgeted context window for
/// the LLM: the first user message (the task) is always kept, then the most
/// recent messages that fit. Pure Dart — fully unit-testable.
library;

import 'agent_types.dart';

/// In-memory session store with budget-aware context building.
class AgentMemory {
  final Map<String, List<AgentMessage>> _sessions = {};

  /// Start (or restart) a session.
  void startSession(String sessionId) {
    _sessions[sessionId] = [];
  }

  /// Drop a session entirely.
  void clearSession(String sessionId) {
    _sessions.remove(sessionId);
  }

  /// Append a user or assistant message.
  void addMessage(String sessionId, String role, String content) {
    final list = _sessions.putIfAbsent(sessionId, () => []);
    list.add(AgentMessage(role: role, content: content));
  }

  /// Append an assistant turn, preserving the tool calls it requested so
  /// the next request can pair them with their `tool` results.
  void addAssistant(
    String sessionId,
    String content, {
    List<AgentToolCall> toolCalls = const [],
  }) {
    final list = _sessions.putIfAbsent(sessionId, () => []);
    list.add(AgentMessage(
      role: 'assistant',
      content: content,
      toolCalls: toolCalls,
    ));
  }

  /// Append a tool result (stored as a `tool` message, rendered for the
  /// next LLM call with its call id + name for traceability).
  void addToolResult(
    String sessionId,
    String toolCallId,
    String toolName,
    String output, {
    int maxChars = 12000,
  }) {
    final list = _sessions.putIfAbsent(sessionId, () => []);
    var capped = output;
    if (capped.length > maxChars) {
      capped = '${capped.substring(0, maxChars)}\n…(truncated)';
    }
    list.add(AgentMessage(
      role: 'tool',
      content: capped,
      toolCallId: toolCallId,
      toolName: toolName,
    ));
  }

  /// Number of stored messages (for tests / UI counters).
  int messageCount(String sessionId) => _sessions[sessionId]?.length ?? 0;

  /// Build the budgeted context for the next LLM call.
  ///
  /// Keeps the first user message plus the newest messages that fit inside
  /// [maxChars]. Emits OpenAI-protocol messages (assistant `tool_calls` +
  /// `tool` results with matching ids) so multi-turn tool use survives the
  /// window trim. Pure Dart.
  List<Map<String, dynamic>> getContext(String sessionId,
      {int maxChars = 60000}) {
    final all = _sessions[sessionId] ?? const <AgentMessage>[];
    if (all.isEmpty) return const [];

    var used = 0;
    final picked = <AgentMessage>[];
    for (var i = all.length - 1; i >= 0; i--) {
      final m = all[i];
      final cost = _cost(m);
      if (picked.isNotEmpty && used + cost > maxChars) break;
      picked.add(m);
      used += cost;
      if (used >= maxChars) break;
    }

    // A tool result without the assistant message that requested it is an
    // invalid provider request. Walk back to the owning assistant turn.
    if (picked.isNotEmpty && picked.last.role == 'tool') {
      final oldest = all.indexOf(picked.last);
      for (var j = oldest - 1; j >= 0; j--) {
        if (all[j].role == 'assistant' && all[j].toolCalls.isNotEmpty) {
          picked.add(all[j]);
          break;
        }
        if (all[j].role != 'tool') break;
      }
    }

    final ordered = picked.reversed.toList();

    // Always keep the task (first user message) when trimming dropped it.
    final firstUser = _firstUser(all);
    if (firstUser != null &&
        ordered.isNotEmpty &&
        !_sameMessage(ordered.first, firstUser)) {
      ordered.insert(0, firstUser);
    }

    // Never start a request with an orphaned tool result.
    while (ordered.isNotEmpty && ordered.first.role == 'tool') {
      ordered.removeAt(0);
    }

    return [for (final m in ordered) m.toMap()];
  }

  /// Compact intermediate messages in a session into a summary snippet.
  /// Walks the cut boundary backward so a `tool` result is never separated
  /// from its owning `assistant` turn.
  void compactMemory(String sessionId) {
    final list = _sessions[sessionId];
    if (list == null || list.length < 8) return;

    final firstUser = _firstUser(list);
    var cut = list.length - 4;
    while (cut > 1 && list[cut].role == 'tool') {
      cut--;
    }
    if (cut <= 1) return;

    final recent = list.sublist(cut);
    final middle = list.sublist(1, cut);

    final summaryParts = <String>[];
    for (final m in middle) {
      if (m.role == 'user') {
        final s = m.content.replaceAll('\n', ' ');
        summaryParts.add('User asked: ${s.length > 80 ? '${s.substring(0, 80)}…' : s}');
      } else if (m.role == 'assistant' && m.content.isNotEmpty) {
        final short = m.content.split('\n').first;
        summaryParts.add('Agent replied: ${short.length > 80 ? '${short.substring(0, 80)}…' : short}');
      } else if (m.role == 'assistant' && m.toolCalls.isNotEmpty) {
        final names = m.toolCalls.map((c) => c.name).join(', ');
        summaryParts.add('Agent called tools: $names');
      }
    }

    if (summaryParts.isEmpty) return;

    final summaryMsg = AgentMessage(
      role: 'user',
      content: '[Prior conversation summary]\n${summaryParts.take(8).join('\n')}',
    );

    _sessions[sessionId] = [
      if (firstUser != null) firstUser,
      summaryMsg,
      ...recent,
    ];
  }

  /// Summarize older plain-text chat turns for `/compact` while keeping
  /// the newest [keepLast] turns intact.
  static List<Map<String, dynamic>> summarizeChatHistory(
    List<Map<String, dynamic>> input, {
    int keepLast = 4,
  }) {
    if (input.length <= keepLast) return input;
    final cut = input.length - keepLast;
    final older = input.sublist(0, cut);
    final recent = input.sublist(cut);
    final parts = <String>[];
    for (final m in older) {
      final role = (m['role'] ?? 'user').toString();
      final raw = (m['content'] ?? '').toString().replaceAll('\n', ' ').trim();
      if (raw.isEmpty) continue;
      final clipped = raw.length > 100 ? '${raw.substring(0, 100)}…' : raw;
      parts.add('${role == 'assistant' ? 'Agent' : 'User'}: $clipped');
    }
    if (parts.isEmpty) return recent;
    return [
      {
        'role': 'user',
        'content': '[Compacted earlier turns]\n${parts.take(8).join('\n')}',
      },
      ...recent,
    ];
  }

  /// Rough context cost: text plus a small allowance for tool-call JSON.
  static int _cost(AgentMessage m) {
    var cost = m.content.length;
    for (final call in m.toolCalls) {
      cost += 48 + call.id.length + call.name.length;
    }
    return cost;
  }

  AgentMessage? _firstUser(List<AgentMessage> all) {
    for (final m in all) {
      if (m.role == 'user') return m;
    }
    return null;
  }

  bool _sameMessage(AgentMessage a, AgentMessage b) =>
      a.role == b.role && a.content == b.content;
}
