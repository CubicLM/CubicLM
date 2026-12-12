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

  /// Refresh git status & branch info for the active project.
  Future<void> refreshGitStatus() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      gitBranch.value = null;
      gitStatusSummary.value = null;
      return;
    }
    try {
      final dir = await ws.dirFor(pid);
      if (!await Directory('${dir.path}/.git').exists()) {
        gitBranch.value = null;
        gitStatusSummary.value = null;
        return;
      }
      final res = Get.isRegistered<SandboxManager>()
          ? await Get.find<SandboxManager>().run(
              'git status --short --branch',
              workDir: dir.path,
              timeout: const Duration(seconds: 10),
            )
          : await HostBackend().run(
              'git status --short --branch',
              workDir: dir.path,
              timeout: const Duration(seconds: 10),
            );
      if (res.exitCode == 0) {
        final lines = res.stdout.trim().split('\n');
        if (lines.isNotEmpty && lines.first.startsWith('## ')) {
          final branchLine = lines.first.substring(3).trim();
          gitBranch.value = branchLine.split('...').first;
          gitStatusSummary.value = '${lines.length - 1} changed';
          return;
        }
      }
    } catch (_) {}
    gitBranch.value = null;
    gitStatusSummary.value = null;
  }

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
        final lines = out.split('\n');
        for (final l in lines.take(200)) {
          termAppend(l, ok: result.success);
        }
        final preview = lines.take(60).join('\n');
        _systemNote('```text\n$preview${lines.length > 60 ? '\n…(${lines.length - 60} more lines)' : ''}\n```');
      } else {
        _systemNote(result.success ? 'Command completed with no output.' : 'Command failed.');
      }
    } catch (e) {
      termAppend('$e', ok: false);
      _systemNote('Command failed: $e');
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
      gitBranch.value = null;
      gitStatusSummary.value = null;
      return;
    }
    final list = await ws.listFiles(pid);
    files.assignAll(list);
    await refreshGitStatus();
  }

  /// Open a file in the viewer (preview-truncated read).
  /// Documents (PDF/Office) show their extracted text instead of
  /// raw bytes.
  Future<void> openProjectFile(String path) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) return;
    final ext = path.split('.').last.toLowerCase();
    const docExts = {'pdf', 'docx', 'pptx', 'xlsx', 'odt', 'ods', 'odp'};
    if (docExts.contains(ext)) {
      try {
        final dir = await ws.dirFor(pid);
        final abs = '${dir.path}/$path';
        String text;
        if (ext == 'pdf' || ext == 'pptx') {
          text = await DocumentExtractorService.extractText(abs, ext);
        } else {
          final bytes = await File(abs).readAsBytes();
          final doc = await OfficeIO.read(
              DocFile(name: path.split('/').last, bytes: bytes));
          text = doc.toPlainText();
        }
        if (text.trim().isEmpty) {
          text =
              '(No extractable text — this looks like a scanned-image document.)';
        }
        const cap = 200000;
        fileContents[path] = (
          text: text.length > cap ? text.substring(0, cap) : text,
          truncated: text.length > cap,
        );
        openFile.value = path;
        return;
      } catch (_) {
        // Fall through to the plain preview read.
      }
    }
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
          'pdf', 'docx', 'pptx', 'xlsx', 'odt', 'ods', 'odp',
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
      String extracted;
      if (const {'docx', 'xlsx', 'odt', 'ods', 'odp'}.contains(extension)) {
        final docBytes = await File(path).readAsBytes();
        final doc = await OfficeIO.read(DocFile(name: name, bytes: docBytes));
        extracted = doc.toPlainText();
      } else {
        extracted =
            await DocumentExtractorService.extractText(path, extension);
      }
      if (extracted.trim().isEmpty) {
        AppSnackbar.showTop('No readable text',
            'Could not extract text from $name — it may be a scanned-image document.');
      }
      // Keep the original inside the open project so the agent can
      // read it fully with read_document (the prompt excerpt below
      // is capped, which would truncate long documents).
      final pid2 = projectId.value;
      final ws2 = _ws;
      if (pid2 != null && pid2.isNotEmpty && ws2 != null) {
        try {
          final dir = await ws2.dirFor(pid2);
          var safeName = name
              .replaceAll('\\', '/')
              .split('/')
              .last
              .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_');
          if (safeName.isEmpty || safeName == '.' || safeName == '..') {
            safeName = 'attachment.$extension';
          }
          var dest = '${dir.path}/$safeName';
          final srcAbs = File(path).absolute.path.replaceAll('\\', '/');
          var n = 2;
          while (await File(dest).exists() && dest != srcAbs) {
            final dot = safeName.lastIndexOf('.');
            final stem =
                dot > 0 ? safeName.substring(0, dot) : safeName;
            final extPart = dot > 0 ? safeName.substring(dot) : '';
            dest = '${dir.path}/$stem-$n$extPart';
            n++;
            if (n > 20) break;
          }
          if (dest != srcAbs) {
            await File(path).copy(dest);
            await refreshFiles();
            extracted =
                '[Saved into this workspace as "$safeName" — use the read_document tool on "$safeName" to read the full document beyond this excerpt.]\n$extracted';
          }
        } catch (_) {}
      }
      selectedFileContent.value = extracted;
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

  /// One-click commit with a generated conventional-commit message.
  Future<void> commitChanges() async {
    final message = autoCommitMessage();
    _systemNote('Committing: `$message`');
    await runTermCommand('git add -A && git commit -m "$message"');
  }

  /// Derive a readable commit message from the files the last run touched.
  String autoCommitMessage() {
    final files = changedFiles.toList();
    if (files.isEmpty) return 'chore: update workspace';
    final lower = files.map((f) => f.toLowerCase()).toList();
    bool any(bool Function(String) test) => lower.any(test);
    bool all(bool Function(String) test) => lower.every(test);

    var prefix = 'feat';
    if (all((f) => f.endsWith('.md'))) {
      prefix = 'docs';
    } else if (any((f) => f.contains('test'))) {
      prefix = 'test';
    } else if (all((f) =>
        f.endsWith('.json') ||
        f.endsWith('.yaml') ||
        f.endsWith('.yml') ||
        f.endsWith('.toml'))) {
      prefix = 'chore';
    } else if (any((f) => f.endsWith('.css'))) {
      prefix = 'style';
    } else if (any((f) => f.contains('fix'))) {
      prefix = 'fix';
    }
    final names = files.take(3).map((f) => f.split('/').last).join(', ');
    final suffix = files.length > 3 ? ' +${files.length - 3} more' : '';
    return '$prefix: update $names$suffix'
        .replaceAll('\n', ' ')
        .replaceAll('"', "'");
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
      _notify('New chat', 'Previous chats stay in the switcher.');
    }
  }

  void _notify(String title, String message) {
    if (Get.overlayContext == null && Get.context == null) return;
    try {
      AppSnackbar.showTop(title, message);
    } catch (_) {}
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
    activity.value = 'Thinking…';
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
    final runTools = <String>[];

    try {
      final stream = runner.run(
        text,
        config: AgentConfig(
          maxIterations: maxIterations.value,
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
            activity.value = 'Writing response…';
            break;
          case AgentEventKind.user:
            break;
          case AgentEventKind.reasoning:
            break;
          case AgentEventKind.toolCompleted:
            runTools.add(event.toolName);
            for (final f in event.modifiedFiles) {
              if (!changedFiles.contains(f)) changedFiles.add(f);
            }
            activity.value = event.argsPreview.isEmpty
                ? event.toolName
                : '${event.toolName} ${event.argsPreview}';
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
            activity.value = '${event.toolName}…';
            break;
          case AgentEventKind.complete:
            break;
        }
      }
    } catch (e) {
      error.value = e.toString();
    } finally {
      running.value = false;
      activity.value = '';
      _stopElapsed();
      if (error.value != null) {
        _agentLog('agent run failed',
            warn: true, details: error.value);
        // Environment/workspace failures the model cannot fix get their own
        // ERROR row so the workspace's weaknesses stay visible in System Logs.
        AgentDiagnostics.runFailed(error.value!);
      } else if (_cancelled) {
        AppLogService.trailAction('agent run cancelled');
      } else {
        AppLogService.trailAction('agent run finished');
      }
      var finalAnswer = answer.value.trim();
      if (finalAnswer.isEmpty && (runTools.isNotEmpty || changedFiles.isNotEmpty)) {
        final uniqueTools = runTools.toSet().join(', ');
        final touched = changedFiles.isEmpty ? '' : ' Modified: ${changedFiles.join(', ')}.';
        finalAnswer = '[Executed tools: $uniqueTools.$touched]';
      }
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

  /// Continue an interrupted or iteration-limited run without wiping the
  /// user's composer draft.
  Future<void> continueRun() async {
    await runWithPrompt(
        'Continue from where you stopped and finish the remaining steps.');
  }

  /// Run the agent with an explicit prompt (e.g. Preview error auto-fix).
  Future<void> runWithPrompt(String overridePrompt) async {
    if (running.value || overridePrompt.trim().isEmpty) return;
    final previous = prompt.value;
    prompt.value = overridePrompt.trim();
    try {
      await run();
    } finally {
      if (prompt.value == overridePrompt.trim()) {
        prompt.value = previous;
      }
    }
  }

  /// Create a new project from a starter template and select it.
  Future<AgentProject?> createTemplateProject(
      String name, String templateType) async {
    final ws = _ws;
    if (ws == null || running.value) return null;
    final proj = await ws.createProjectFromTemplate(name, templateType);
    await selectProject(proj.id);
    _notify('Project created', '${proj.name} ($templateType)');
    return proj;
  }

  /// Rename the active project.
  Future<void> renameCurrentProject(String newName) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null || newName.trim().isEmpty) {
      return;
    }
    await ws.renameProject(pid, newName.trim());
    ws.projects.refresh();
  }

  /// Fork the active project and switch to the fork.
  Future<void> forkCurrentProject() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null || running.value) return;
    final forked = await ws.forkProject(pid);
    if (forked != null) {
      await selectProject(forked.id);
      _notify('Project forked', forked.name);
    }
  }

  /// Delete the active project and clear selection.
  Future<void> deleteCurrentProject() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null || running.value) return;
    await ws.deleteProject(pid);
    await selectProject(null);
    _notify('Deleted', 'Project removed.');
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
        if (checkpointId.value == null && changedFiles.isEmpty) {
          _systemNote('Nothing to undo — no active run changes.');
          return true;
        }
        await undoAll();
        _systemNote('Reverted changed files back to the checkpoint baseline.');
        return true;
      case '/plan':
        if (rest.isEmpty) {
          planMode.value = !planMode.value;
          _systemNote(
            planMode.value
                ? 'Plan mode ON — the next run asks for a numbered plan and your approval before any tool runs.'
                : 'Plan mode OFF — the agent works directly.',
          );
          return true;
        }
        prompt.value = rest;
        planMode.value = true;
        await run();
        return true;
      case '/test':
        final detected = await _detectTestCommand();
        _systemNote('Running `$detected` …');
        await runTermCommand(detected);
        return true;
      case '/commit':
        final message = (rest.isEmpty ? 'chore: agent workspace update' : rest)
            .replaceAll('\n', ' ')
            .replaceAll('"', "'")
            .trim();
        _systemNote('Committing staged + unstaged changes: `$message`');
        await runTermCommand('git add -A && git commit -m "$message"');
        return true;
      case '/lint':
        _systemNote('Running workspace syntax and lint check...');
        await _runWorkspaceLintCheck();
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

  /// Workspace-wide syntax check using the same verifier the agent loop
  /// uses after every edit (JSON parse, `node --check`, `python ast.parse`,
  /// `php -l`). Files whose runtime is missing are skipped, not failed.
  Future<void> _runWorkspaceLintCheck() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      _systemNote('No active project to lint.');
      return;
    }
    try {
      final dir = await ws.dirFor(pid);
      final verifier = EditVerifier(
        maxFiles: 25,
        run: (command, {required workDir, required timeout}) async {
          final result = Get.isRegistered<SandboxManager>()
              ? await Get.find<SandboxManager>()
                  .run(command, workDir: workDir, timeout: timeout)
              : await HostBackend()
                  .run(command, workDir: workDir, timeout: timeout);
          return VerifyRunResult(
            stdout: result.stdout,
            stderr: result.stderr,
            exitCode: result.exitCode,
            timedOut: result.timedOut,
          );
        },
      );
      final files = await ws.listFiles(pid);
      final finding = await verifier.verify(files, dir.path);
      if (finding == null) {
        _systemNote(
          '**Lint passed** — no syntax issues in the checkable files '
          '(JSON / JS / Python / PHP).',
        );
      } else {
        _systemNote('**Lint warnings**\n\n```\n${finding.output}\n```');
      }
    } catch (e) {
      _systemNote('Lint check failed to run: $e');
    }
  }

  /// Best-effort test command for the open project, from its manifests.
  Future<String> _detectTestCommand() async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) return 'npm test';
    Future<String?> read(String path) => ws.readFile(pid, path);

    final pkg = await read('package.json');
    if (pkg != null) {
      try {
        final json = jsonDecode(pkg);
        final scripts = json is Map ? json['scripts'] : null;
        final test = scripts is Map ? (scripts['test']?.toString() ?? '') : '';
        final t = test.toLowerCase();
        if (t.contains('react-scripts')) return 'npm test -- --watchAll=false';
        if (t.contains('vitest')) return 'npm test -- --run';
        if (t.contains('jest')) return 'npm test -- --watchAll=false';
      } catch (_) {}
      return 'npm test';
    }
    if (await read('pubspec.yaml') != null) return 'flutter test';
    if (await read('Cargo.toml') != null) return 'cargo test';
    if (await read('go.mod') != null) return 'go test ./...';
    if (await read('pyproject.toml') != null ||
        await read('pytest.ini') != null ||
        await read('requirements.txt') != null ||
        await read('setup.py') != null) {
      return 'python3 -m pytest -q';
    }
    if (await read('composer.json') != null) return 'composer test';
    final makefile = await read('Makefile');
    if (makefile != null &&
        RegExp(r'^test\s*:', multiLine: true).hasMatch(makefile)) {
      return 'make test';
    }
    return 'npm test';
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

  /// `/compact` — summarize older turns while keeping the newest turns intact.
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
    final summarized = AgentMemory.summarizeChatHistory(chat.history, keepLast: 4);
    chat.history = AgentChat.capHistory(summarized);
    chats[i] = chat;
    await _saveChats();
    _systemNote(
      'Compacted history: $before → ${chat.history.length} messages '
      '(older turns summarized). The chat transcript is unchanged.',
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

  /// Deploy project files to Vercel or Netlify via DeployService.
  Future<void> deployProject(String provider, String token) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      AppSnackbar.showTop('Deploy failed', 'No project selected.');
      return;
    }
    try {
      AppSnackbar.showTop('Deploying...', 'Preparing project files for $provider');
      final dir = await ws.dirFor(pid);
      final binaryMap = <String, Uint8List>{};
      final list = await ws.listFiles(pid);
      for (final path in list) {
        if (path.endsWith('/')) continue;
        if (exportZipExcludedPrefixes.any((p) => path.startsWith(p))) continue;
        try {
          final bytes = await File('${dir.path}/$path').readAsBytes();
          if (bytes.length > 5 * 1024 * 1024) continue;
          binaryMap[path] = bytes;
        } catch (_) {}
      }
      final deployService = Get.isRegistered<DeployService>()
          ? Get.find<DeployService>()
          : Get.put(DeployService());
      final project = ws.projects.firstWhereOrNull((p) => p.id == pid);
      final projName = project?.name ?? 'cubiclm-app';
      final result = await deployService.deploy(
        provider: provider,
        token: token,
        projectName: projName,
        files: const {},
        binaryFiles: binaryMap,
      );
      AppSnackbar.showTop('Deployed successfully!', result.url);
      _systemNote('**Deployment successful!**\n\n- Provider: ${result.provider}\n- URL: [${result.url}](${result.url})');
    } catch (e) {
      AppSnackbar.showTop('Deploy failed', '$e');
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

  // ── Enhanced Workspace & Agent Features (1, 2, 3, 4) ─────────────

  /// Create a new file in the active project workspace.
  Future<void> createNewProjectFile(String path, String content) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) {
      AppSnackbar.showTop('Error', 'No active project selected.');
      return;
    }
    try {
      await ws.writeFile(pid, path, content);
      await ws.touch(pid);
      await refreshFiles();
      AppSnackbar.showTop('File Created', 'Successfully created $path');
      AppLogService.trailAction('agent file created: $path');
    } catch (e) {
      AppSnackbar.showTop('Creation Failed', '$e');
    }
  }

  /// Delete a file from the active project workspace.
  Future<void> deleteProjectFile(String path) async {
    final pid = projectId.value;
    final ws = _ws;
    if (pid == null || pid.isEmpty || ws == null) return;
    try {
      await ws.deleteFile(pid, path);
      await ws.touch(pid);
      await refreshFiles();
      if (openFile.value == path) {
        openFile.value = null;
      }
      fileContents.remove(path);
      AppSnackbar.showTop('File Deleted', 'Successfully deleted $path');
      AppLogService.trailAction('agent file deleted: $path');
    } catch (e) {
      AppSnackbar.showTop('Deletion Failed', '$e');
    }
  }

  /// Clear terminal output lines.
  void clearTerminal() {
    termLines.clear();
    AppSnackbar.showTop('Terminal Cleared', 'Terminal output buffer cleared.');
  }

  /// Retry the last agent run prompt if available.
  Future<void> retryLastRun() async {
    final lastPrompt = prompt.value.trim().isNotEmpty ? prompt.value : (chats.isNotEmpty ? chats.first.prompt : '');
    if (lastPrompt.isEmpty) {
      AppSnackbar.showTop('Nothing to Retry', 'No recent prompt found to retry.');
      return;
    }
    AppSnackbar.showTop('Retrying Run', 'Re-submitting last prompt with diagnostics...');
    prompt.value = lastPrompt;
    await run();
  }
}
