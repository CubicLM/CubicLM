/// CubicLM Agentic Workspace — GetX controller for the general agent.
///
/// Owns the run lifecycle: prompt → [AgentRunner] event stream → trace UI,
/// plus disk-backed per-file undo/accept via [CheckpointManager] against
/// the run's checkpoint, and checkpoint rollback via [AgentWorkspaceService].
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../controllers/settings_controller.dart';
import '../services/agent/agent_memory.dart';
import '../services/agent/agent_diagnostics.dart';
import '../services/agent/agent_runner.dart';
import '../services/agent/agent_types.dart';
import '../services/agent/edit_verifier.dart';
import '../services/agent_progress_service.dart';
import '../services/sandbox/host_backend.dart';
import '../services/sandbox/sandbox_manager.dart';
import '../services/agent_workspace.dart';
import '../services/app_log_service.dart';
import '../services/document_extractor_service.dart';
import '../services/documents/doc_models.dart';
import '../services/documents/office_io.dart';
import '../services/tools/tool_interface.dart';
import '../services/tools/tool_registry.dart';
import '../services/tools/todo_tools.dart';
import '../services/workspace/checkpoint_manager.dart';
import '../services/workspace/workspace_manager.dart';
import '../utils/app_snackbar.dart';
import '../utils/export_file.dart';
import '../services/deploy_service.dart';

part 'agent/agent_runner_attachments.dart';
part 'agent/agent_runner_chats.dart';
part 'agent/agent_runner_commands.dart';
part 'agent/agent_runner_files.dart';
part 'agent/agent_runner_git.dart';
part 'agent/agent_runner_projects.dart';
part 'agent/agent_runner_run.dart';
part 'agent/agent_runner_terminal.dart';

/// One line in the agent terminal pane.
class TerminalLine {
  final String text;
  final bool ok;
  final bool muted;

  const TerminalLine({required this.text, this.ok = true, this.muted = false});
}

/// Directories never included in a project ZIP (Mobile-Harness parity,
/// plus CubicLM-internal state): VCS metadata, dependency installs,
/// build output, agent checkpoints.
const exportZipExcludedPrefixes = {
  '.git/',
  '.claude/',
  '.gradle/',
  'node_modules/',
  'build/',
  '.dart_tool/',
  '.checkpoints/',
};

/// Controller for AgentWorkspaceView (lazy-put by the view).
class AgentRunnerController extends GetxController {
  final prompt = ''.obs;
  final projectId = RxnString();
  final useLocal = false.obs;
  final planMode = false.obs;
  final running = false.obs;
  final importing = false.obs;

  final events = <AgentEvent>[].obs;

  /// Latest activity label for the floating progress banner shown while the
  /// user is on the Files / Terminal / Preview tabs.
  final activity = ''.obs;
  final answer = ''.obs;
  final changedFiles = <String>[].obs;
  final checkpointId = RxnString();
  final error = RxnString();
  final maxIterations = 24.obs;

  // ── Git & Version Control ───────────────────────────────────────
  final gitBranch = RxnString();
  final gitStatusSummary = RxnString();

  // ── Project file explorer (OpenCode/Claude-Code parity) ──
  final files = <String>[].obs;

  /// Path currently open in the file viewer.
  final openFile = RxnString();

  /// Opened-file contents (preview-truncated), path → record.
  final fileContents = <String, ({String text, bool truncated})>{}.obs;

  // ── Checkpoints browser ──
  final checkpoints = <ProjectCheckpoint>[].obs;

  // ── Agent terminal (project-jailed shell, RunCommandTool) ──
  final termLines = <TerminalLine>[].obs;
  final termRunning = false.obs;
  // ── Composer attachments (chat-composer parity) ─────────────────
  final selectedImagePath = RxnString();
  final selectedImageBase64 = RxnString();
  final selectedFileName = RxnString();
  final selectedFileType = RxnString();
  final selectedFileSize = 0.obs;
  final selectedFileContent = RxnString();


  /// Mentions keep jail-safe relative paths; spaces get shell-style quotes.
  static String sanitizeForMention(String path) =>
      path.contains(' ') ? '"$path"' : path;

  // ── Chat switcher state (Mobile-Harness multi-chat parity) ──────
  // The null project (Q&A mode) uses the pseudo-id 'qa'.
  final chats = <AgentChat>[].obs;
  final activeChatId = RxnString();

  static String chatScope(String? pid) =>
      (pid == null || pid.isEmpty) ? 'qa' : pid;

  // ── Voice input (chat-composer parity) ──────────────────────────
  final sttAvailable = false.obs;
  final isListening = false.obs;
  final _speech = stt.SpeechToText();

  /// inference mode the model-switcher sheet changes.
  void syncInferenceMode() {
    try {
      if (Get.isRegistered<SettingsController>()) {
        useLocal.value =
            Get.find<SettingsController>().inferenceMode.value != 'cloud';
      }
    } catch (_) {}
  }

  @override
  void onInit() {
    super.onInit();
    loadChatsFor(projectId.value);
    syncInferenceMode();
    _initStt();
    try {
      if (Get.isRegistered<SettingsController>()) {
        // inferenceMode is an RxString — follow the model-switcher sheet.
        ever<String>(Get.find<SettingsController>().inferenceMode,
            (_) => syncInferenceMode());
      }
    } catch (_) {}
  }

  /// Switch project (loads its chats + prunes abandoned quick ones).
  Future<void> selectProject(String? id) async {
    if (running.value) return;
    projectId.value = id;
    openFile.value = null;
    fileContents.clear();
    await loadChatsFor(id);
    await refreshFiles();
    await refreshCheckpoints();
  }

  /// Compact, JSON-safe trace event for chat persistence.
  static Map<String, dynamic> _eventToMap(AgentEvent e) {
    String cap(String s) =>
        s.length > 4000 ? '${s.substring(0, 4000)}…' : s;
    return {
      'kind': e.kind.name,
      'text': cap(e.text),
      'toolName': e.toolName,
      'argsPreview': e.argsPreview,
      'output': cap(e.output),
      'success': e.success,
      'outputChars': e.outputChars,
      'modifiedFiles': e.modifiedFiles.take(50).toList(),
      'checkpointId': e.checkpointId,
      'maxIterations': e.maxIterations,
      'timestampMs': e.timestampMs,
    };
  }

  static AgentEvent? _eventFromMap(Map raw) {
    AgentEventKind kind;
    try {
      kind = AgentEventKind.values
          .firstWhere((k) => k.name == raw['kind']?.toString());
    } catch (_) {
      return null;
    }
    final modified = raw['modifiedFiles'];
    return AgentEvent(
      kind: kind,
      text: (raw['text'] ?? '').toString(),
      toolName: (raw['toolName'] ?? '').toString(),
      argsPreview: (raw['argsPreview'] ?? '').toString(),
      output: (raw['output'] ?? '').toString(),
      success: raw['success'] != false,
      outputChars: (raw['outputChars'] as num?)?.toInt() ?? 0,
      modifiedFiles: modified is List
          ? modified.map((e) => e.toString()).toList()
          : const [],
      checkpointId: (raw['checkpointId'] ?? '').toString(),
      maxIterations: raw['maxIterations'] == true,
      timestampMs: (raw['timestampMs'] as num?)?.toInt() ?? 0,
    );
  }


  FileDiff _diff = const FileDiff();
  FileDiff get diff => _diff;

  bool _cancelled = false;

  /// Agent-lane logging: trail every run, warning row only on failure
  /// (prompts never enter logs). Never throws.
  void _agentLog(String message, {bool warn = false, Object? details}) {
    try {
      AppLogService.trailAction(message);
      if (warn && Get.isRegistered<AppLogService>()) {
        Get.find<AppLogService>().warning(
          message,
          details: details,
          category: LogCategory.agent,
        );
      }
    } catch (_) {}
  }

  /// Live elapsed-time counter for the running agent (Mobile-Harness
  /// parity: "Working… 1:23"). Ticks while [running], frozen otherwise.
  final elapsed = ''.obs;
  int? _runStartedMs;
  Timer? _elapsedTimer;

  /// m:ss / h:mm:ss for [ms]. Pure for unit tests.
  static String formatElapsed(int ms) {
    final total = ms < 0 ? 0 : ms ~/ 1000;
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    final mm = h > 0 ? m.toString().padLeft(2, '0') : '$m';
    return '${h > 0 ? '$h:' : ''}$mm:${s.toString().padLeft(2, '0')}';
  }

  void _startElapsed() {
    _stopElapsed();
    _runStartedMs = DateTime.now().millisecondsSinceEpoch;
    elapsed.value = formatElapsed(0);
    _elapsedTimer =
        Timer.periodic(const Duration(seconds: 1), (_) {
      final start = _runStartedMs;
      if (start == null) return;
      elapsed.value = formatElapsed(
          DateTime.now().millisecondsSinceEpoch - start);
    });
  }

  void _stopElapsed() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
  }

  @override
  void onClose() {
    _stopElapsed();
    try {
      _speech.stop();
    } catch (_) {}
    super.onClose();
  }

  AgentRunner? get _runner =>
      Get.isRegistered<AgentRunner>() ? Get.find<AgentRunner>() : null;

  CheckpointManager? get _checkpoints => Get.isRegistered<CheckpointManager>()
      ? Get.find<CheckpointManager>()
      : null;

  AgentWorkspaceService? get _ws => Get.isRegistered<AgentWorkspaceService>()
      ? Get.find<AgentWorkspaceService>()
      : null;

  AgentProgressService? get _progress =>
      Get.isRegistered<AgentProgressService>()
          ? Get.find<AgentProgressService>()
          : null;

  /// Live task plan (from the agent's todo_write tool, if it ran one).
  List<TodoItem> get todos {
    try {
      if (!Get.isRegistered<ToolRegistry>()) return const [];
      final tool = Get.find<ToolRegistry>().getTool('todo_write');
      if (tool is TodoWriteTool) return tool.current.toList();
    } catch (_) {}
    return const [];
  }

  /// Toggle done status of a todo item at [index].
  void toggleTodo(int index) {
    try {
      if (!Get.isRegistered<ToolRegistry>()) return;
      final tool = Get.find<ToolRegistry>().getTool('todo_write');
      if (tool is TodoWriteTool && index >= 0 && index < tool.current.length) {
        final item = tool.current[index];
        final newStatus = item.status == 'completed' ? 'pending' : 'completed';
        final updated = List<TodoItem>.from(tool.current);
        updated[index] = TodoItem(content: item.content, status: newStatus);
        tool.current.assignAll(updated);
      }
    } catch (_) {}
  }

  // ── Slash commands (Claude-Code / OpenCode parity) ──────────────
  //
  // The composer accepts `/command` lines that act on the workspace
  // itself instead of being sent to the model. `!cmd` is handled by the
  // view (it pushes the line into the live project terminal).

  static const slashCommands = <String, String>{
    '/help': 'Show every workspace command',
    '/init': 'Create AGENTS.md describing this project',
    '/rules': 'Show the project rules the agent follows',
    '/clear': 'Start a fresh chat (history stays in the switcher)',
    '/new': 'Same as /clear',
    '/undo': 'Undo every file the last run changed',
    '/accept': 'Accept every changed file as the new baseline',
    '/plan': 'Toggle Plan mode (numbered steps before tools)',
    '/compact': 'Trim the replayed history to the last few turns',
    '/terminal': 'Run the rest of the line in the project terminal',
    '/model': 'Open the model switcher',
    '/test': 'Run project tests in terminal',
    '/commit': 'Stage all changes and git commit (optional message)',
    '/lint': 'Perform workspace syntax and lint check',
  };

  /// Rules files the agent reads, in priority order.
  static const rulesFiles = [
    'AGENTS.md',
    'CLAUDE.md',
    '.cubiclm/rules.md',
    '.cursorrules',
  ];

}
