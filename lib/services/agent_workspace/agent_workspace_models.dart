part of '../agent_workspace.dart';

/// True for checkpoint-storage paths (`.checkpoints/...`) — never
/// project files, excluded from listings and checkpoint diffs.
bool isCheckpointStoragePath(String path) {
  final p = path.replaceAll('\\', '/');
  return p == '.checkpoints' || p.startsWith('.checkpoints/');
}

/// Agent-IDE project workspace (MVP: local-first).
///
/// - Metadata lives in Hive settings JSON (`agent_projects`): no new box.
/// - Files live under app documents `agent_projects/<id>/` (OS-sandboxed).
/// - Every path is jailed: absolute, `..`, and oversized writes rejected.
/// - Caps mirror the web-builder parser (30 files / 200KB / 5MB).
class AgentProject {
  final String id;
  String name;
  String framework;
  int updatedMs;

  /// True when the name was auto-generated (quick project): empty ones
  /// are pruned automatically (Mobile-Harness parity).
  bool quick;

  AgentProject({
    required this.id,
    required this.name,
    required this.framework,
    required this.updatedMs,
    this.quick = false,
  });

  factory AgentProject.fromMap(Map m) => AgentProject(
        id: (m['id'] ?? '').toString(),
        name: (m['name'] ?? 'Untitled').toString(),
        framework: (m['framework'] ?? 'Single HTML').toString(),
        updatedMs: (m['updatedMs'] is int)
            ? m['updatedMs'] as int
            : int.tryParse(m['updatedMs'].toString()) ?? 0,
        quick: m['quick'] == true,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'framework': framework,
        'updatedMs': updatedMs,
        'quick': quick,
      };
}

/// One saved conversation in a project's chat switcher
/// (Mobile-Harness `ProjectChat` parity: auto-titled, index-persisted).
class AgentChat {
  /// Max chats kept per project.
  static const maxPerProject = 20;

  /// Stored prompt/answer truncation (display + re-run, not full trace).
  static const maxPromptChars = 5000;
  static const maxAnswerChars = 20000;

  final String id;
  String title;
  String prompt;
  String answer;
  int updatedMs;

  /// Compact transcript trace (tool cards, reasoning, completion), so
  /// reopening a chat shows what the agent actually did — not just the
  /// final answer. Stored as JSON-safe maps.
  List<Map<String, dynamic>> events;

  /// Prior turns in OpenAI chat shape (user/assistant), replayed to the
  /// model so follow-ups like "now add tests" keep the thread. Tool calls
  /// from past runs are summarized in the assistant answers, not replayed
  /// (their ids are no longer executable).
  List<Map<String, dynamic>> history;

  AgentChat({
    required this.id,
    required this.title,
    required this.prompt,
    required this.answer,
    required this.updatedMs,
    this.events = const [],
    this.history = const [],
  });

  /// Max trace events persisted per chat.
  static const maxEvents = 200;

  /// Max prior messages kept for context (newest win).
  static const maxHistoryMessages = 40;

  /// Max total chars of persisted history.
  static const maxHistoryChars = 40000;

  /// Auto-title from the first user message (42 chars, MH parity).
  static String autoTitle(String prompt) {
    final first = prompt.trim().split('\n').first.trim();
    if (first.isEmpty) return 'New chat';
    return first.length <= 42 ? first : '${first.substring(0, 42)}…';
  }

  factory AgentChat.fromMap(Map m) => AgentChat(
        id: (m['id'] ?? '').toString(),
        title: (m['title'] ?? 'New chat').toString(),
        prompt: (m['prompt'] ?? '').toString(),
        answer: (m['answer'] ?? '').toString(),
        updatedMs: (m['updatedMs'] is int)
            ? m['updatedMs'] as int
            : int.tryParse(m['updatedMs'].toString()) ?? 0,
        events: (m['events'] is List)
            ? [
                for (final e in m['events'] as List)
                  if (e is Map) Map<String, dynamic>.from(e),
              ]
            : const [],
        history: (m['history'] is List)
            ? [
                for (final h in m['history'] as List)
                  if (h is Map)
                    {
                      'role': (h['role'] ?? 'user').toString(),
                      'content': (h['content'] ?? '').toString(),
                    },
              ]
            : const [],
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'prompt': prompt.length > maxPromptChars
            ? prompt.substring(0, maxPromptChars)
            : prompt,
        'answer': answer.length > maxAnswerChars
            ? answer.substring(0, maxAnswerChars)
            : answer,
        'updatedMs': updatedMs,
        'events': events.length > maxEvents
            ? events.sublist(events.length - maxEvents)
            : events,
        'history': capHistory(history),
      };

  /// Keep the newest [maxHistoryMessages] / [maxHistoryChars] worth of
  /// turns, never starting with an assistant message.
  static List<Map<String, dynamic>> capHistory(
      List<Map<String, dynamic>> input) {
    final out = <Map<String, dynamic>>[];
    var used = 0;
    for (var i = input.length - 1; i >= 0; i--) {
      final m = input[i];
      final role = (m['role'] ?? 'user').toString();
      if (role != 'user' && role != 'assistant') continue;
      final content = (m['content'] ?? '').toString();
      if (content.trim().isEmpty) continue;
      if (out.length >= maxHistoryMessages) break;
      if (out.isNotEmpty && used + content.length > maxHistoryChars) break;
      out.add({'role': role, 'content': content});
      used += content.length;
    }
    final ordered = out.reversed.toList();
    while (ordered.isNotEmpty && ordered.first['role'] == 'assistant') {
      ordered.removeAt(0);
    }
    // A turn with no assistant reply (failed/cancelled run) must not leave
    // two user messages in a row for the next request.
    while (ordered.isNotEmpty && ordered.last['role'] == 'user') {
      ordered.removeLast();
    }
    return ordered;
  }
}
/// A snapshot of project files at a point in time.
class ProjectCheckpoint {
  final String id;
  final String label;
  final int timestampMs;
  final int fileCount;
  final int insertions;
  final int deletions;

  ProjectCheckpoint({
    required this.id,
    required this.label,
    required this.timestampMs,
    required this.fileCount,
    this.insertions = 0,
    this.deletions = 0,
  });

  factory ProjectCheckpoint.fromMap(Map m) => ProjectCheckpoint(
        id: (m['id'] ?? '').toString(),
        label: (m['label'] ?? '').toString(),
        timestampMs: m['timestampMs'] is int
            ? m['timestampMs'] as int
            : int.tryParse(m['timestampMs'].toString()) ?? 0,
        fileCount: m['fileCount'] is int
            ? m['fileCount'] as int
            : int.tryParse(m['fileCount'].toString()) ?? 0,
        insertions: m['insertions'] ?? 0,
        deletions: m['deletions'] ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'label': label,
        'timestampMs': timestampMs,
        'fileCount': fileCount,
        'insertions': insertions,
        'deletions': deletions,
      };
}

/// Quick-project display names (Mobile-Harness parity): a readable
/// `Adjective Pioneer` pair, e.g. "Curious Lovelace".
const _quickAdjectives = [
  'bright',
  'calm',
  'clever',
  'curious',
  'gentle',
  'nimble',
  'quiet',
  'swift',
  'wise',
  'bold',
];

/// Historical computing/science pioneers (no living celebrities).
const _quickPioneers = [
  'turing',
  'lovelace',
  'hopper',
  'tesla',
  'curie',
  'ramanujan',
  'bose',
  'kalam',
  'faraday',
  'darwin',
];

String _titleCase(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// Generate a unique quick-project name not in [existing] (up to 20
/// tries, then a numeric suffix — same guarantee as the reference app).
/// Pure for unit tests.
String generateQuickProjectName(Set<String> existing, {int? seed}) {
  var nonce = seed ?? DateTime.now().microsecondsSinceEpoch;
  String candidate() {
    final adj = _quickAdjectives[nonce % _quickAdjectives.length];
    nonce ~/= _quickAdjectives.length;
    final pio = _quickPioneers[nonce % _quickPioneers.length];
    nonce = nonce ~/ _quickPioneers.length + 1;
    return '${_titleCase(adj)} ${_titleCase(pio)}';
  }

  var name = candidate();
  for (var i = 0; i < 20 && existing.contains(name); i++) {
    name = candidate();
  }
  if (existing.contains(name)) {
    var n = 2;
    while (existing.contains('$name $n')) {
      n++;
    }
    return '$name $n';
  }
  return name;
}

