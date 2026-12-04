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
import '../services/agent/agent_runner.dart';
import '../services/agent/agent_types.dart';
import '../services/agent_progress_service.dart';
import '../services/agent_workspace.dart';
import '../services/app_log_service.dart';
import '../services/document_extractor_service.dart';
import '../services/tools/tool_interface.dart';
import '../services/tools/tool_registry.dart';
import '../services/tools/todo_tools.dart';
import '../services/workspace/checkpoint_manager.dart';
import '../services/workspace/workspace_manager.dart';
import '../utils/app_snackbar.dart';
import '../utils/export_file.dart';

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
  final answer = ''.obs;
  final changedFiles = <String>[].obs;
  final checkpointId = RxnString();
  final error = RxnString();

  // ── Project file explorer (OpenCode/Claude-Code parity) ─────────
  final files = <String>[].obs;

  /// Path currently open in the file viewer.
  final openFile = RxnString();

  /// Opened-file contents (preview-truncated), path → record.
  final fileContents = <String, ({String text, bool truncated})>{}.obs;

  // ── Checkpoints browser ─────────────────────────────────────────
  final checkpoints = <ProjectCheckpoint>[].obs;

  // ── Agent terminal (project-jailed shell, RunCommandTool) ───────
  final termLines = <TerminalLine>[].obs;
  final termRunning = false.obs;

  /// Add one line to the agent terminal pane.
  void termAppend(String text, {bool ok = true, bool muted = false}) {
    termLines.add(TerminalLine(text: text, ok: ok, muted: muted));
  }

  /// Run one shell command through the same RunCommandTool the agent
  /// uses — jailed to the project, classified by SandboxService, and
  /// gated by the approval dialog for risky commands.
  Future<void> runTermCommand(String command) async {
    final cmd = command.trim();
    if (cmd.isEmpty || termRunning.value || running.value) return;
    if (!Get.isRegistered<ToolRegistry>()) {
      termAppend('ToolRegistry is not running.', ok: false);
      return;
    }
    termRunning.value = true;
    termAppend('\$ $cmd', muted: true);
    try {
      final pid = projectId.value;
      final wsPath = (pid == null || pid.isEmpty)
          ? ''
          : ((await _ws?.dirFor(pid))?.path ?? '');
      final result = await Get.find<ToolRegistry>().callTool(
        'run_command',
        {'command': cmd, 'timeout_seconds': 120},
        ToolContext(
          workspacePath: wsPath,
          approve: (_, __) async => true, // registry still gates by risk
        ),
      );
      final out = result.output.trim();
      if (out.isNotEmpty) {
        for (final l in out.split('\n').take(200)) {
          termAppend(l, ok: result.success);
        }
      }
    } catch (e) {
      termAppend('$e', ok: false);
    } finally {
      termRunning.value = false;
    }
  }

  // ── File explorer actions ───────────────────────────────────────

  /// Reload the project file list (jail-safe relative paths).
  Future<void> refreshFiles() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      files.clear();
      return;
    }
    final list = await ws.listFiles(pid);
    files.assignAll(list);
  }

  /// Open a file in the viewer (preview-truncated read).
  Future<void> openProjectFile(String path) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) return;
    final rec = await ws.readFilePreview(pid, path);
    fileContents[path] = rec;
    openFile.value = path;
  }

  /// Insert an @mention for [path] at the end of the prompt.
  void insertMention(String path) {
    prompt.value =
        '${prompt.value.trimRight()} @${sanitizeForMention(path)}'.trim();
  }

  /// Mentions keep jail-safe relative paths; spaces get shell-style quotes.
  static String sanitizeForMention(String path) =>
      path.contains(' ') ? '"$path"' : path;

  // ── Checkpoints browser actions ─────────────────────────────────

  Future<void> refreshCheckpoints() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      checkpoints.clear();
      return;
    }
    checkpoints.assignAll(await ws.listCheckpoints(pid));
  }

  /// Restore the whole project to a saved checkpoint.
  Future<void> restoreCheckpoint(String id) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null || running.value) return;
    final restored = await ws.rollbackToCheckpoint(pid, id);
    checkpointId.value = id; // per-file undo now diffs against it
    await refreshFiles();
    await refreshDiff();
    AppSnackbar.showTop('Restored',
        '$restored file(s) restored — checkpoint is now the undo baseline.');
  }

  Future<void> deleteCheckpoint(String id) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) return;
    await ws.deleteCheckpoint(pid, id);
    if (checkpointId.value == id) checkpointId.value = null;
    await refreshCheckpoints();
  }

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

  /// Toggle speech recognition; recognized words land in [prompt].
  Future<void> toggleListening() async {
    try {
      if (isListening.value) {
        await _speech.stop();
        isListening.value = false;
        return;
      }
      if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
        var mic = await Permission.microphone.status;
        if (!mic.isGranted) {
          mic = await Permission.microphone.request();
        }
        if (!mic.isGranted) return;
      }
      if (!sttAvailable.value) {
        try {
          sttAvailable.value = await _speech.initialize();
        } catch (_) {
          sttAvailable.value = false;
        }
        if (!sttAvailable.value) {
          AppSnackbar.showTop('Voice Input Unavailable',
              'Speech recognition is not available on this device.');
          return;
        }
      }
      await _speech.listen(
        onResult: (result) {
          prompt.value = result.recognizedWords;
        },
        listenOptions: stt.SpeechListenOptions(
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 4),
          localeId: _sttLocaleId(),
        ),
      );
      isListening.value = true;
    } catch (_) {
      isListening.value = false;
    }
  }

  String _sttLocaleId() {
    var code = 'en';
    try {
      if (Get.isRegistered<SettingsController>()) {
        code = Get.find<SettingsController>().locale.value.code;
      }
    } catch (_) {}
    const map = {
      'bn': 'bn-BD', 'hi': 'hi-IN', 'ar': 'ar-SA', 'zh': 'zh-CN',
      'es': 'es-ES', 'fr': 'fr-FR', 'ja': 'ja-JP', 'ko': 'ko-KR',
      'pt': 'pt-BR', 'de': 'de-DE', 'tr': 'tr-TR', 'id': 'id-ID',
      'ru': 'ru-RU', 'ur': 'ur-PK',
    };
    return map[code] ?? 'en-US';
  }

  // ── Composer attachments (chat-composer parity) ─────────────────
  final selectedImagePath = RxnString();
  final selectedImageBase64 = RxnString();
  final selectedFileName = RxnString();
  final selectedFileType = RxnString();
  final selectedFileSize = 0.obs;
  final selectedFileContent = RxnString();

  bool get hasAttachment =>
      selectedFileName.value != null || selectedImagePath.value != null;

  Future<void> pickImage() async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (file != null) {
        await handleFile(file.path, file.name);
      }
    } catch (e) {
      AppSnackbar.showTop('Image Pick Failed', 'Could not pick an image.');
    }
  }

  Future<void> takePhoto() async {
    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      AppSnackbar.showTop('Camera Unavailable',
          'Photo capture needs the Android app — pick an image instead.');
      return;
    }
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (file != null) {
        await handleFile(file.path, file.name);
      }
    } catch (e) {
      AppSnackbar.showTop('Camera Failed', 'Could not capture a photo.');
    }
  }

  Future<void> pickFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'png', 'jpg', 'jpeg', 'webp', 'gif', 'heic',
          'txt', 'md', 'json', 'csv', 'log', 'yaml', 'yml', 'xml',
          'dart', 'kt', 'java', 'js', 'ts', 'py',
          'c', 'cpp', 'h', 'hpp', 'go', 'rs', 'rb', 'php', 'html', 'css',
        ],
        withData: kIsWeb,
      );
      if (result == null) return;
      final file = result.files.single;
      if (file.path == null) return;
      await handleFile(file.path!, file.name,
          size: file.size, bytes: file.bytes);
    } catch (e) {
      AppSnackbar.showTop('File Pick Failed', '$e');
    }
  }

  /// Route a picked file: images become vision attachments, text/code
  /// files are extracted and appended to the run prompt.
  Future<void> handleFile(String path, String name,
      {int? size, Uint8List? bytes}) async {
    try {
      final extension = name.split('.').last.toLowerCase();
      const imageExt = ['png', 'jpg', 'jpeg', 'webp', 'gif', 'heic'];
      if (imageExt.contains(extension)) {
        selectedImagePath.value = path;
        selectedImageBase64.value =
            (kIsWeb && bytes != null) ? base64Encode(bytes) : null;
        selectedFileName.value = name;
        selectedFileType.value = 'image';
        selectedFileSize.value = size ?? await File(path).length();
        selectedFileContent.value = null;
        return;
      }
      selectedFileName.value = name;
      selectedFileType.value = extension;
      selectedFileSize.value = size ?? await File(path).length();
      selectedFileContent.value = 'Extracting text…';
      selectedFileContent.value =
          await DocumentExtractorService.extractText(path, extension);
    } catch (e) {
      AppSnackbar.showTop('File Failed', '$e');
    }
  }

  void clearImage() {
    selectedImagePath.value = null;
    selectedImageBase64.value = null;
    if (selectedFileType.value == 'image') clearFile();
  }

  void clearFile() {
    selectedFileName.value = null;
    selectedFileType.value = null;
    selectedFileSize.value = 0;
    selectedFileContent.value = null;
    selectedImagePath.value = null;
    selectedImageBase64.value = null;
  }

  void clearAttachments() {
    selectedImagePath.value = null;
    selectedImageBase64.value = null;
    selectedFileName.value = null;
    selectedFileType.value = null;
    selectedFileSize.value = 0;
    selectedFileContent.value = null;
  }

  /// Probe speech availability at startup so the mic button shows when
  /// the engine can listen (chat-composer parity).
  Future<void> _initStt() async {
    try {
      if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) return;
      sttAvailable.value = await _speech.initialize();
    } catch (_) {
      sttAvailable.value = false;
    }
  }

  /// Keep the agent's local/cloud toggle in sync with the global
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

  /// Load chats for a scope; guarantees at least one (fresh) chat.
  Future<void> loadChatsFor(String? pid) async {
    final ws = _ws;
    final scope = chatScope(pid);
    List<AgentChat> loaded = [];
    try {
      if (ws != null) {
        loaded = await ws.loadChats(scope);
        await ws.pruneEmptyProjects();
      }
    } catch (_) {}
    chats.assignAll(loaded);
    if (loaded.isEmpty) {
      await newChat(silent: true);
    } else {
      _showChat(loaded.first);
    }
  }

  /// Start a fresh chat (keeps the composer; clears trace display).
  Future<void> newChat({bool silent = false}) async {
    if (running.value) return;
    await _persistCurrentChat();
    final chat = AgentChat(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: 'New chat',
      prompt: '',
      answer: '',
      updatedMs: DateTime.now().millisecondsSinceEpoch,
    );
    chats.insert(0, chat);
    activeChatId.value = chat.id;
    events.clear();
    answer.value = '';
    checkpointId.value = null;
    error.value = null;
    changedFiles.clear();
    _diff = const FileDiff();
    await _saveChats();
    if (!silent) {
      AppSnackbar.showTop('New chat', 'Previous chats stay in the switcher.');
    }
  }

  /// Load a saved chat into the composer + trace display.
  Future<void> selectChat(String id) async {
    if (running.value) return;
    await _persistCurrentChat();
    final i = chats.indexWhere((c) => c.id == id);
    if (i < 0) return;
    _showChat(chats[i]);
  }

  /// Render one chat's saved turns (no persistence side effects).
  void _showChat(AgentChat chat) {
    activeChatId.value = chat.id;
    prompt.value = chat.prompt;
    answer.value = chat.answer;
    if (chat.history.isEmpty && chat.answer.trim().isNotEmpty) {
      chat.history = AgentChat.capHistory([
        {'role': 'user', 'content': chat.prompt},
        {'role': 'assistant', 'content': chat.answer},
      ]);
    }
    events.clear();
    for (final raw in chat.events) {
      final event = _eventFromMap(raw);
      if (event != null) events.add(event);
    }
    if (events.isEmpty && chat.answer.isNotEmpty) {
      events.add(AgentEvent.text(chat.answer));
    }
    changedFiles.clear();
    _diff = const FileDiff();
    checkpointId.value = null;
    error.value = null;
  }

  /// Delete a chat (keeps at least one fresh chat around).
  Future<void> deleteChat(String id) async {
    if (running.value) return;
    chats.removeWhere((c) => c.id == id);
    if (activeChatId.value == id) activeChatId.value = null;
    if (chats.isEmpty) {
      await newChat(silent: true);
    } else if (activeChatId.value == null) {
      _showChat(chats.first);
    }
    await _saveChats();
  }

  /// Persist the active chat's prompt + answer (called when a run ends
  /// and when leaving a chat). No-op for empty composers.
  Future<void> _persistCurrentChat({
    List<Map<String, dynamic>>? history,
  }) async {
    try {
      final text = prompt.value.trim();
      if (text.isEmpty) return;
      final ws = _ws;
      if (ws == null) return;
      final now = DateTime.now().millisecondsSinceEpoch;
      final i = chats.indexWhere((c) => c.id == activeChatId.value);
      if (i < 0) return;
      final chat = chats[i];
      chat.prompt = text;
      chat.answer = answer.value;
      chat.updatedMs = now;
      chat.events = [
        for (final event in events)
          if (event.kind != AgentEventKind.toolStarted)
            _eventToMap(event),
      ];
      if (history != null) {
        chat.history = AgentChat.capHistory(history);
      } else if (chat.history.isEmpty && chat.answer.trim().isNotEmpty) {
        // Backward compatibility: older chats stored only prompt+answer.
        chat.history = AgentChat.capHistory([
          {'role': 'user', 'content': text},
          {'role': 'assistant', 'content': chat.answer},
        ]);
      }
      if (chat.title == 'New chat') {
        chat.title = AgentChat.autoTitle(text);
      }
      chats[i] = chat;
      chats.sort((a, b) => b.updatedMs.compareTo(a.updatedMs));
      await _saveChats();
    } catch (_) {}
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

  Future<void> _saveChats() async {
    try {
      await _ws?.saveChats(chatScope(projectId.value), chats.toList());
    } catch (_) {}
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

  /// Start a run with the current prompt/project/attachments.
  Future<void> run() async {
    final runner = _runner;
    if (runner == null) {
      error.value = 'AgentRunner is not running yet. Restart the app.';
      return;
    }
    var text = prompt.value.trim();
    if (text.isEmpty || running.value) return;

    _cancelled = false;
    running.value = true;
    // Continuing a chat keeps its transcript (newChat() already cleared a
    // fresh one); echo this turn so the conversation reads top-to-bottom.
    final displayPrompt = text;
    final activeIdx = chats.indexWhere((c) => c.id == activeChatId.value);
    final priorHistory = activeIdx < 0
        ? <Map<String, dynamic>>[]
        : List<Map<String, dynamic>>.from(chats[activeIdx].history);
    events.add(AgentEvent.user(displayPrompt));
    answer.value = '';
    changedFiles.clear();
    checkpointId.value = null;
    error.value = null;
    _diff = const FileDiff();
    _startElapsed();

    // Attachments ride with the prompt (chat-composer parity): file
    // contents join the text, images go to the cloud provider only.
    String? imageBase64;
    try {
      imageBase64 = selectedImageBase64.value ??
          (selectedImagePath.value != null
              ? base64Encode(await File(selectedImagePath.value!)
                  .readAsBytes())
              : null);
      if (imageBase64 != null && imageBase64.length > 5 * 1024 * 1024) {
        imageBase64 = null; // too large for a request body
      }
    } catch (_) {
      imageBase64 = null;
    }
    final fileName = selectedFileName.value;
    final fileContent = selectedFileContent.value;
    if (fileName != null &&
        fileContent != null &&
        fileContent.trim().isNotEmpty &&
        fileContent != 'Extracting text…') {
      final clipped = fileContent.length > 40000
          ? '${fileContent.substring(0, 40000)}…'
          : fileContent;
      text = '$text\n\n[Attached file: $fileName]\n$clipped';
    }
    clearAttachments();

    final pid = projectId.value;
    _agentLog('agent run started '
        '(${useLocal.value ? 'local' : 'cloud'}'
        '${pid == null || pid.isEmpty ? ', Q&A' : ', project'})');

    // Clear the previous plan so a stale checklist never shows.
    try {
      if (Get.isRegistered<ToolRegistry>()) {
        final tool = Get.find<ToolRegistry>().getTool('todo_write');
        if (tool is TodoWriteTool) tool.current.clear();
      }
    } catch (_) {}

    await _progress?.showStarted(useLocal.value ? 'Local agent' : 'Agent');

    try {
      final stream = runner.run(
        text,
        config: AgentConfig(
          useLocal: useLocal.value,
          projectId: pid,
          planMode: planMode.value,
          imageBase64: imageBase64,
        ),
        history: priorHistory,
      );
      await for (final event in stream) {
        if (_cancelled) break;
        events.add(event);
        switch (event.kind) {
          case AgentEventKind.text:
            answer.value +=
                (answer.value.isEmpty ? '' : '\n\n') + event.text;
            break;
          case AgentEventKind.user:
            break;
          case AgentEventKind.reasoning:
            break;
          case AgentEventKind.toolCompleted:
            for (final f in event.modifiedFiles) {
              if (!changedFiles.contains(f)) changedFiles.add(f);
            }
            await _progress?.showProgress(event.toolName);
            break;
          case AgentEventKind.checkpoint:
            checkpointId.value = event.checkpointId;
            break;
          case AgentEventKind.error:
            error.value = event.text;
            break;
          case AgentEventKind.cancelled:
            break;
          case AgentEventKind.toolStarted:
          case AgentEventKind.complete:
            break;
        }
      }
    } catch (e) {
      error.value = e.toString();
    } finally {
      running.value = false;
      _stopElapsed();
      if (error.value != null) {
        _agentLog('agent run failed',
            warn: true, details: error.value);
      } else if (_cancelled) {
        AppLogService.trailAction('agent run cancelled');
      } else {
        AppLogService.trailAction('agent run finished');
      }
      final finalAnswer = answer.value.trim();
      final updatedHistory = <Map<String, dynamic>>[
        ...priorHistory,
        {'role': 'user', 'content': displayPrompt},
        if (finalAnswer.isNotEmpty)
          {'role': 'assistant', 'content': finalAnswer},
      ];
      await _persistCurrentChat(history: updatedHistory);
      await refreshDiff();
      await refreshFiles();
      await refreshCheckpoints();
      if (_cancelled) {
        await _progress?.cancel();
      } else if (error.value != null) {
        await _progress?.showFinished('Agent failed');
      } else {
        await _progress?.showFinished('Agent finished');
      }
    }
  }

  /// Request cancellation (checked between loop steps).
  void cancel() {
    _cancelled = true;
    _runner?.cancel();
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
    '/compact': 'Trim the replayed history to the last few turns',
    '/terminal': 'Run the rest of the line in the project terminal',
    '/model': 'Open the model switcher',
  };

  /// Rules files the agent reads, in priority order.
  static const rulesFiles = [
    'AGENTS.md',
    'CLAUDE.md',
    '.cubiclm/rules.md',
    '.cursorrules',
  ];

  /// Execute a `/command`. Returns true when [text] was a command (and
  /// must not be sent to the model). Never throws.
  Future<bool> handleSlashCommand(String text) async {
    final raw = text.trim();
    if (!raw.startsWith('/')) return false;
    final space = raw.indexOf(' ');
    final cmd = (space < 0 ? raw : raw.substring(0, space)).toLowerCase();
    final rest = space < 0 ? '' : raw.substring(space + 1).trim();

    switch (cmd) {
      case '/help':
        _systemNote(
          '**Workspace commands**\n\n'
          '${slashCommands.entries.map((e) => '- `${e.key}` — ${e.value}').join('\n')}\n\n'
          'Anything else goes to the agent. Prefix a line with `!` to run it '
          'in the project terminal (e.g. `!npm test`).',
        );
        return true;
      case '/new':
      case '/clear':
        await newChat();
        prompt.value = '';
        return true;
      case '/undo':
        await undoAll();
        _systemNote('Reverted every file changed by the last run.');
        return true;
      case '/accept':
        await acceptAll();
        _systemNote('Accepted the current files as the new baseline.');
        return true;
      case '/compact':
        await _compactHistory();
        return true;
      case '/rules':
        final body = await _readRulesText();
        _systemNote(body.isEmpty
            ? 'No rules file yet. Run `/init` to create `AGENTS.md`.'
            : '**Project rules in effect**\n\n```\n$body\n```');
        return true;
      case '/init':
        final created = await _writeAgentsFile();
        _systemNote(created);
        return true;
      case '/terminal':
        _systemNote(rest.isEmpty
            ? 'Usage: `/terminal <command>` — or type `!<command>`.'
            : 'Handled by the terminal pane.');
        return rest.isNotEmpty;
      default:
        _systemNote(
          'Unknown command `$cmd`. Try `/help` for the full list.',
        );
        return true;
    }
  }

  /// Append a synthetic assistant card (no model call).
  void _systemNote(String markdown) {
    events.add(AgentEvent.text(markdown));
    answer.value =
        (answer.value.isEmpty ? '' : '${answer.value}\n\n') + markdown;
  }

  Future<String> _readRulesText() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) return '';
    for (final name in AgentRunnerController.rulesFiles) {
      final text = await ws.readFile(pid, name);
      if (text != null && text.trim().isNotEmpty) {
        return text.length > 8000 ? '${text.substring(0, 8000)}…' : text;
      }
    }
    return '';
  }

  /// `/init` — write a factual AGENTS.md from the file tree (no model
  /// call, so it works offline and never invents files).
  Future<String> _writeAgentsFile() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      return 'Open a project first.';
    }
    final existing = await ws.readFile(pid, 'AGENTS.md');
    if (existing != null && existing.trim().isNotEmpty) {
      return '`AGENTS.md` already exists — edit it in the Files tab, or '
          'delete it and run `/init` again.';
    }
    final files = await ws.listFiles(pid);
    if (files.isEmpty) return 'This project has no files yet.';

    final exts = <String, int>{};
    for (final f in files) {
      final dot = f.lastIndexOf('.');
      final ext = dot < 0 ? '(none)' : f.substring(dot + 1).toLowerCase();
      exts[ext] = (exts[ext] ?? 0) + 1;
    }
    final langs = exts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final project = _ws?.projects.firstWhereOrNull((p) => p.id == pid);
    final topDirs = <String>{};
    for (final f in files) {
      final slash = f.indexOf('/');
      if (slash > 0) topDirs.add(f.substring(0, slash));
    }

    final buffer = StringBuffer()
      ..writeln('# AGENTS.md')
      ..writeln()
      ..writeln('Instructions for AI coding agents working in this project.')
      ..writeln()
      ..writeln('## Project')
      ..writeln('- Name: ${project?.name ?? 'Untitled'}')
      ..writeln('- Framework: ${project?.framework ?? 'unknown'}')
      ..writeln('- Files: ${files.length}')
      ..writeln('- Languages: '
          '${langs.take(6).map((e) => '.${e.key} (${e.value})').join(', ')}')
      ..writeln('- Top-level: '
          '${topDirs.isEmpty ? '(flat)' : topDirs.take(12).join(', ')}')
      ..writeln()
      ..writeln('## Working agreement')
      ..writeln('- Read a file before editing it; never invent contents.')
      ..writeln('- Prefer `edit_file` over rewriting whole files.')
      ..writeln('- Keep diffs small and focused on the request.')
      ..writeln('- Run the project\'s tests/build after changing code.')
      ..writeln('- Summarize what changed and how to verify it.')
      ..writeln()
      ..writeln('## Key files')
      ..writeln(files.take(30).map((f) => '- `$f`').join('\n'));

    final err = await ws.writeFile(pid, 'AGENTS.md', buffer.toString());
    if (err != null) return 'Could not write AGENTS.md: $err';
    await refreshFiles();
    return 'Created `AGENTS.md` from the project tree '
        '(${files.length} files). The agent now follows it on every run.';
  }

  /// `/compact` — keep the newest turns so long sessions stay in budget.
  Future<void> _compactHistory() async {
    final i = chats.indexWhere((c) => c.id == activeChatId.value);
    if (i < 0) {
      _systemNote('Nothing to compact yet.');
      return;
    }
    final chat = chats[i];
    final before = chat.history.length;
    if (before <= 4) {
      _systemNote('History is already short ($before messages).');
      return;
    }
    final keep = chat.history.sublist(before - 4);
    chat.history = AgentChat.capHistory(keep);
    chats[i] = chat;
    await _saveChats();
    _systemNote(
      'Compacted history: $before → ${chat.history.length} messages. '
      'The chat transcript is unchanged; only what gets replayed to the '
      'model was trimmed.',
    );
  }

  /// Re-diff the project against the run's checkpoint baseline.
  Future<void> refreshDiff() async {
    final pid = projectId.value;
    final cpId = checkpointId.value;
    final cp = _checkpoints;
    if (pid == null || pid.isEmpty || cpId == null || cp == null) return;
    try {
      _diff = await cp.diffAgainstCheckpoint(pid, cpId);
      changedFiles.assignAll(_diff.allChanged);
    } catch (_) {}
  }

  /// Undo one file to its baseline content.
  Future<void> undoFile(String path) async {
    final pid = projectId.value;
    final cpId = checkpointId.value;
    final cp = _checkpoints;
    if (pid == null || pid.isEmpty || cpId == null || cp == null) return;
    final err = await cp.undoFile(pid, cpId, path);
    if (err == null) {
      await refreshDiff();
    } else {
      error.value = err;
    }
  }

  /// Undo every changed file.
  Future<void> undoAll() async {
    final pid = projectId.value;
    final cpId = checkpointId.value;
    final cp = _checkpoints;
    if (pid == null || pid.isEmpty || cpId == null || cp == null) return;
    await cp.undoAll(pid, cpId, _diff);
    await refreshDiff();
  }

  /// Accept one file: the baseline follows it, so later undo-all skips it.
  Future<void> acceptFile(String path) async {
    final pid = projectId.value;
    final cpId = checkpointId.value;
    final cp = _checkpoints;
    if (pid == null || pid.isEmpty || cpId == null || cp == null) return;
    final err = await cp.acceptFile(pid, cpId, path);
    if (err == null) {
      await refreshDiff();
    } else {
      error.value = err;
    }
  }

  /// Accept the current state (baseline follows every changed file).
  Future<void> acceptAll() async {
    final pid = projectId.value;
    final cpId = checkpointId.value;
    final cp = _checkpoints;
    if (pid == null || pid.isEmpty || cpId == null || cp == null) {
      _diff = const FileDiff();
      changedFiles.clear();
      return;
    }
    await cp.acceptAll(pid, cpId, _diff);
    await refreshDiff();
  }

  /// Roll back the whole project to the pre-run checkpoint.
  Future<void> rollbackCheckpoint() async {
    final pid = projectId.value;
    final cpId = checkpointId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || cpId == null || ws == null) return;
    try {
      await ws.rollbackToCheckpoint(pid, cpId);
      await refreshDiff();
    } catch (_) {}
  }

  /// Export the selected project as a ZIP (auto-saved + Share sheet).
  ///
  /// Excludes VCS/dependency/build/checkpoint dirs ([exportZipExcludedPrefixes])
  /// and skips files over 10 MB so one huge asset can't OOM the encoder.
  Future<void> exportProjectZip() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      AppSnackbar.showTop('No project', 'Select a project first.');
      return;
    }
    try {
      final dir = await ws.dirFor(pid);
      final archive = Archive();
      var skipped = 0;
      for (final path in await ws.listFiles(pid)) {
        if (exportZipExcludedPrefixes.any((p) => path.startsWith(p))) {
          continue;
        }
        try {
          final bytes = await File('${dir.path}/$path').readAsBytes();
          if (bytes.length > 10 * 1024 * 1024) {
            skipped++;
            continue;
          }
          archive.addFile(ArchiveFile(path, bytes.length, bytes));
        } catch (_) {
          skipped++;
        }
      }
      if (archive.isEmpty) {
        AppSnackbar.showTop('Nothing to export', 'The project is empty.');
        return;
      }
      final out = ZipEncoder().encode(archive);
      if (out.isEmpty) throw Exception('ZIP encoder returned nothing.');
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final safeName = pid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
      await ExportFile.quickExport(
        bytes: Uint8List.fromList(out),
        fileName: 'cubiclm_project_${safeName}_$stamp.zip',
        mimeType: 'application/zip',
        category: 'agent',
      );
      if (skipped > 0) {
        AppSnackbar.showTop(
            'Export done', '$skipped file(s) skipped (too large).');
      }
      AppLogService.trailAction(
          'project exported (ZIP${skipped > 0 ? ', $skipped skipped' : ''})');
    } catch (e) {
      AppSnackbar.showTop('Export failed', '$e');
      _agentLog('project export failed', warn: true, details: '$e');
    }
  }

  /// Import an external folder (SAF picker on Android) as a new project.
  Future<void> importFolder() async {
    if (importing.value || running.value) return;
    if (!Get.isRegistered<WorkspaceManager>()) {
      AppSnackbar.showTop(
          'Unavailable', 'Workspace manager is not running.');
      return;
    }
    importing.value = true;
    String? stagedDir;
    try {
      String? dir;
      var name = 'Imported';
      if (!kIsWeb && Platform.isAndroid) {
        // Scoped storage blocks direct reads of shared folders: pick a SAF
        // tree, copy it into app-private cache, then import from there.
        final picked = await ExportFile.pickExportFolder(readOnly: true);
        if (picked == null) return; // user cancelled
        name = picked['name']?.trim() ?? '';
        final copied = await ExportFile.copyTreeToCache(picked['uri'] ?? '');
        stagedDir = copied?['path']?.toString();
        if (stagedDir == null || stagedDir.isEmpty) {
          AppSnackbar.showTop(
              'Import failed',
              'Could not read that folder. Pick it again and allow access; '
                  'cloud-only providers may not expose files.');
          _agentLog('project import failed', warn: true,
              details: picked['uri']);
          return;
        }
        dir = stagedDir;
      } else {
        try {
          dir = await FilePicker.getDirectoryPath(
            dialogTitle: 'Pick a project folder to import',
          );
        } catch (e) {
          AppSnackbar.showTop('Picker failed', '$e');
          return;
        }
        if (dir == null || dir.isEmpty) return; // user cancelled
        name = dir.split(Platform.pathSeparator).last;
      }
      final project = await Get.find<WorkspaceManager>()
          .importExternalDirectory(dir, name.isEmpty ? 'Imported' : name);
      if (project == null) {
        AppSnackbar.showTop(
            'Import failed',
            'Could not read that folder. On Android, pick a folder in '
                'internal storage (not a cloud/SAF provider) and grant '
                'storage access, then retry.');
        _agentLog('project import failed', warn: true, details: dir);
        return;
      }
      projectId.value = project.id;
      await loadChatsFor(project.id);
      await refreshFiles();
      await refreshCheckpoints();
      AppSnackbar.showTop(
          'Imported', '${project.name} is ready (${files.length} files).');
      AppLogService.trailAction('project imported (${project.id})');
    } finally {
      importing.value = false;
      if (stagedDir != null) {
        try {
          await Directory(stagedDir).delete(recursive: true);
        } catch (_) {}
      }
    }
  }
}
