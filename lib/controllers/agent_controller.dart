import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show compute, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../controllers/settings_controller.dart';
import '../services/agent_workspace.dart';
import '../services/app_log_service.dart';
import '../services/cloud_service.dart';
import '../services/inference_service.dart';
import '../services/preview_server.dart';
import '../services/runtime/ansi.dart';
import '../services/cubicweb/cubicweb_event.dart';
import '../services/cubicweb/cubicweb_logger.dart';
import '../services/runtime/cli_manager.dart';
import '../services/runtime/cli_manifest.dart';
import '../services/runtime/cloud_runtime.dart';
import '../services/runtime/dev_server_manager.dart';
import '../services/runtime/preview_router.dart';
import '../services/runtime/process_runner.dart';
import '../services/runtime/project_detector.dart';
import '../services/runtime/framework_runtime.dart';
import '../services/runtime/proot_process_runner.dart';
import '../services/runtime/project_validator.dart';
import '../services/runtime/browser_actions.dart';
import '../services/runtime/runtime_manager.dart';
import '../services/agent/agent_runner.dart';
import '../services/agent/agent_types.dart';
import '../services/tools/tool_interface.dart';
import '../services/tools/web_tools.dart';
import '../utils/app_snackbar.dart';
import '../utils/export_file.dart';
import '../utils/web_project.dart';
import '../utils/web_scaffold.dart';
import '../utils/web_templates.dart';
import '../models/preview_step.dart';
part 'agent/agent_controller_workspace.dart';
part 'agent/agent_controller_deps.dart';
part 'agent/agent_controller_agent.dart';
part 'agent/agent_controller_research.dart';
part 'agent/agent_controller_chat.dart';
part 'agent/agent_controller_streaming.dart';
part 'agent/agent_controller_project_files.dart';
part 'agent/agent_controller_suggestions.dart';
part 'agent/agent_controller_builds.dart';
part 'agent/agent_controller_repair.dart';
part 'agent/agent_controller_verify.dart';
part 'agent/agent_controller_runtime.dart';
part 'agent/agent_controller_terminal.dart';

/// Agent-IDE orchestrator (MVP): prompt → files → local preview →
/// console-error repair loop (changed files only, max rounds).
class AgentController extends GetxController {
  static const maxRepairRounds = 3;
  static const maxContextChars = 60000;

  final topic = ''.obs;
  final framework = 'Single HTML'.obs;
  final project = Rxn<AgentProject>();
  final files = <String>[].obs;
  final generating = false.obs;
  final fixing = false.obs;
  final autoFix = true.obs;
  /// Browser Automation: after each AI build, screenshot the live
  /// preview, review it with the model, and auto-fix visual issues.
  final browserAutomation = false.obs;
  bool _verifyRunning = false;
  final planMode = false.obs;
  final extendedThinking = false.obs;
  final webSearch = false.obs;
  
  /// New Builder Settings
  final liveFlushThrottle = 1500.obs; // ms
  final enableLivePreview = true.obs;

  /// Editor word wrap (VS Code style): long lines wrap onto visual
  /// rows; off = single-line rows with horizontal scrolling.
  final wordWrap = true.obs;

  /// Show the preview diagnosis strip ("Vite project detected" steps).
  /// It lives below the preview and collapses to one line; Builder
  /// Settings can hide it entirely.
  final showPreviewDiagnostics = true.obs;

  /// Preview device emulation: 0 desktop, 1 tablet, 2 phone (see
  /// kPreviewDevices). Browser Automation drives this to capture
  /// multi-device screenshots for visual QA.
  final previewDevice = 0.obs;

  /// Code editor theme preset id ('auto' follows app light/dark).
  final codeTheme = 'auto'.obs;

  /// Live pre-fence model text (thinking/plan narration) while a run
  /// streams. Shown in the activity card so users can follow along.
  final liveThinking = ''.obs;

  /// FULL pre-fence thinking text of the current _ask call (capped),
  /// accumulated separately from the 220-char live tail. When the
  /// call ends it lands in the activity timeline as a thinking step
  /// with the complete text in its detail — so the model's actual
  /// reasoning stays readable after the run, not just a tail glimpse.
  String _thinkingFull = '';

  /// Last-saved transcript signature (see _persistTranscript).
  String _persistSig = '';

  /// Active chat id within the open project ('builder-chat' legacy
  /// default; new chats get chat-<ms> ids). Multiple chats per
  /// project persist side by side via loadChats/saveChats.
  final activeChatId = 'builder-chat'.obs;

  /// Last Browser Automation review verdict (issues + planned
  /// interaction actions) — set by _reviewScreenshot, consumed by
  /// verifyPreviewWithAi in the same round.
  ({List<String> issues, List<BrowserAction> actions}) lastReview =
      (issues: const [], actions: const []);

  /// All persisted chats for the open project (newest first) —
  /// drives the chat switcher sheet.
  final projectChats = <AgentChat>[].obs;

  /// Messages sent while a run is busy — drained in order when idle.
  final promptQueue = <String>[].obs;
  final promptQueueImages = <String?>[].obs;

  void queuePrompt(String text, {String? imageBase64}) {
    promptQueue.add(text);
    promptQueueImages.add(imageBase64);
  }

  void removeQueuedPrompt(int index) {
    if (index >= 0 && index < promptQueue.length) {
      promptQueue.removeAt(index);
    }
    if (index >= 0 && index < promptQueueImages.length) {
      promptQueueImages.removeAt(index);
    }
  }

  ({String text, String? imageBase64})? dequeuePrompt() {
    if (promptQueue.isEmpty) return null;
    final text = promptQueue.removeAt(0);
    final img = promptQueueImages.isNotEmpty
        ? promptQueueImages.removeAt(0)
        : null;
    return (text: text, imageBase64: img);
  }

  String currentModelDisplayName() {
    try {
      final s = Get.find<SettingsController>();
      if (s.inferenceMode.value == 'cloud') {
        final m = s.selectedCloudModelName;
        if (m.isEmpty) return 'Cloud';
        return m.contains('/') ? m.split('/').last : m;
      }
      final inf = Get.find<InferenceService>();
      if (inf.isModelLoaded.value && inf.loadedModelName.value.isNotEmpty) {
        return inf.loadedModelName.value.replaceAll(
            RegExp(r'\.(gguf|litertlm|safetensors)$', caseSensitive: false),
            '');
      }
    } catch (_) {}
    return '';
  }

  /// Pre-run file contents for agent-mode tool diffs (path → content).
  final agentBeforeFiles = <String, String>{};

  bool get verifyRunning => _verifyRunning;
  final selectedLibrary = 'Auto'.obs; // Auto | shadcn | Tailwind | Lucide
  final selectedDesignSystem = 'Modern'.obs; // Modern | Retro | Enterprise
  
  /// Stats for the current change
  final lastInsertions = 0.obs;
  final lastDeletions = 0.obs;

  /// Pending plan awaiting user approval (null when no plan pending).
  final pendingPlan = RxnString();

  /// Last modify diffs — file path → (old content, new content).
  final lastDiffs = <String, Map<String, String>>{}.obs;

  /// Live-streamed files mid-generation (path → partial content).
  /// Shown in the Files tab + streaming editor while the AI writes;
  /// cleared once final files land on disk.
  final streamingFiles = <String, String>{}.obs;

  /// True while partial output is being flushed (drives live UI).
  final streamingActive = false.obs;

  /// True once partial files hit disk at least once (live preview on).
  final livePreviewReady = false.obs;

  /// Set by Stop — in-flight awaits can't be aborted, but their results
  /// are discarded and flags reset.
  bool _cancelled = false;

  /// P0 agent mode: use the real tool-calling loop (AgentRunner) for
  /// build/modify instead of one-shot ```files generation. Off by
  /// default — the classic path stays the safe fallback.
  final agentMode = false.obs;

  /// True while the user paused the current run. Streaming chunks are
  /// buffered (not processed) and agent-loop tool exec waits at the
  /// next safe boundary; Resume continues exactly where it left off.
  final paused = false.obs;
  final _pauseWaiters = <Completer<void>>[];

  /// Live web research before a classic (one-shot) build: when on,
  /// the builder searches the web + reads 1–2 top pages first, shows
  /// framed research steps in Chat, and grounds the prompt in real
  /// sources. No database/API key needed (DuckDuckGo HTML + fetch).
  final webResearch = true.obs;

  /// Pause the current run at the next chunk/tool boundary.
  void pauseWork() {
    if (!(generating.value || fixing.value)) return;
    paused.value = true;
    try {
      stepWorking('Paused');
      term('❚❚ paused — tap resume to continue');
    } catch (_) {}
  }

  /// Continue a paused run.
  void resumeWork() {
    if (!paused.value) return;
    paused.value = false;
    final waiters = List<Completer<void>>.from(_pauseWaiters);
    _pauseWaiters.clear();
    for (final w in waiters) {
      if (!w.isCompleted) w.complete();
    }
    try {
      step('phase', 'Resumed');
      term('▶ resumed');
    } catch (_) {}
  }

  /// Await while paused (agent loop between tool calls). Resolves
  /// immediately on cancel so Stop never hangs behind a pause.
  Future<void> _waitIfPaused() async {
    while (paused.value && !_cancelled) {
      final c = Completer<void>();
      _pauseWaiters.add(c);
      await c.future;
    }
  }

  /// True from Stop until the cancelled run's flow actually unwinds
  /// (its finally clears it). While stopping, the UI counts as busy
  /// (sends queue instead of starting a new run) — this serializes
  /// runs so a stale flow can never write its results into a newer
  /// run or a freshly opened project (the old cross-project leak).
  final stopping = false.obs;

  /// Stop the current run NOW: flags reset immediately (composer
  /// leaves busy state, sends queue), the flow discards its results
  /// when its await returns (streaming breaks instantly; a
  /// non-streaming HTTP call finishes in the background but its
  /// files/reply are thrown away), and the finally block clears
  /// [stopping] so the queued prompt drains right after.
  void cancelWork() {
    final wasBusy = generating.value || fixing.value;
    _cancelled = true;
    // Wake any pause waiters so the run unwinds immediately.
    paused.value = false;
    final waiters = List<Completer<void>>.from(_pauseWaiters);
    _pauseWaiters.clear();
    for (final w in waiters) {
      if (!w.isCompleted) w.complete();
    }
    if (!wasBusy) return;
    stopping.value = true;
    generating.value = false;
    fixing.value = false;
    buildStatus.value = null;
    try {
      step('error', 'Stopped by user — discarding this run.');
      _snapshotActivity();
    } catch (_) {}
    term('■ stop requested — run discarded, queued prompts kept');
  }

  final previewUrl = RxnString();
  final consoleError = RxnString();
  final lastError = RxnString();
  final revision = 0.obs;

  /// Runtime-aware preview routing (see services/runtime/).
  final previewKind = ProjectKind.staticSite.obs;
  final previewIssues = <ProjectIssue>[].obs;
  final previewSteps = <PreviewStep>[].obs;
  final previewDecision = Rxn<PreviewDecision>();

  /// Live dev-server URL when the pipeline runs one (null otherwise).
  final devServerUrl = RxnString();
  final devServerStarting = false.obs;

  /// True while `npm run build` validation runs.
  final validatingBuild = false.obs;

  /// Token tracking
  final totalTokensUsed = 0.obs;
  final lastRequestTokens = 0.obs;
  final projectSizeKb = 0.0.obs;

  /// Smart Suggestions
  final suggestions = <String>[].obs;

  /// Runtime Error Details
  final runtimeError = Rxn<Map<String, dynamic>>();

  /// Cloud fallback provider (unconfigured in this build — honest stub).
  final CloudRuntimeProvider cloudRuntime = UnconfiguredCloudRuntime();

  /// Map of path -> {old: string, new: string} for pending AI changes.
  final pendingChanges = <String, Map<String, String>>{}.obs;

  /// True while the user is reviewing pending changes in the diff view.
  final reviewingChanges = false.obs;

  /// Buffer for console logs from the preview WebView.
  final consoleBuffer = <Map<String, dynamic>>[].obs;

  /// Map of checkpoint ID -> screenshot bytes (visual history).
  final checkpointThumbnails = <String, Uint8List>{}.obs;

  /// Map of brand properties (primaryColor, secondaryColor, font, logo).
  final brandIdentity = <String, String>{}.obs;

  /// Correlation id for the current build/modify/fix operation (§23).
  /// Passed to every CubicWeb event so one operation's story rebuilds.
  String currentTraceId = '';

  /// Apply all pending changes from the diff view to the project files.

  final activeCliId = RxnString();
  final detectedCliId = RxnString();
  final detectedCliVersion = RxnString();
  final terminal = <String>[].obs;
  final transcript = <Map<String, dynamic>>[].obs;
  final buildStatus = RxnString();
  final attachedImage = RxnString();
  final pickedElement = RxnString();
  final hoveredElement = RxnString();
  final requestAskFocus = 0.obs;
  final elementPickMode = false.obs;
  final buildSteps = <Map<String, String>>[].obs;
  final _announcedPaths = <String>{};
  int _autoRounds = 0;

  AgentWorkspaceService get _ws => Get.find<AgentWorkspaceService>();
  PreviewServerService get _preview => Get.find<PreviewServerService>();

  /// Latest preview WebView controller (set by the view). Used for
  /// element picking arming + screenshot capture.
  InAppWebViewController? previewWebController;
  int _lastStatusMs = 0;
  int _lastLiveWriteMs = 0;
  // Activity heartbeat: while a run waits on a slow (often
  // non-streaming) model, no steps arrive for minutes and the Chat
  // activity card looks frozen. A periodic timer drops a
  // "still working" thinking step so the timeline stays alive.
  Timer? _heartbeat;
  int _heartbeatStartMs = 0;

  Future<void> deleteProject(String id) async {
    try {
      await Get.find<DevServerManager>().stop(id);
    } catch (_) {}
    if (project.value?.id == id) {
      project.value = null;
      files.clear();
      previewUrl.value = null;
      devServerUrl.value = null;
      previewIssues.clear();
      previewSteps.clear();
      previewDecision.value = null;
      await _preview.stop();
    }
    await _ws.deleteProject(id);
  }

  /// Build the project ZIP bytes (shared by Export + Share).
  /// Returns (bytes, suggested filename) or null when no project.
  Future<({Uint8List bytes, String fileName})?> buildProjectZip() async {
    final p = project.value;
    if (p == null) return null;
    final dir = await _ws.dirFor(p.id);
    final archive = Archive();
    for (final path in await _ws.listFiles(p.id)) {
      // Secrets never ship: .env* excluded by listFiles already, but
      // belt-and-braces for nested paths.
      final base = path.split('/').last.toLowerCase();
      if (base == '.env' || base.startsWith('.env.')) continue;
      final bytes = await File('${dir.path}/$path').readAsBytes();
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
    }
    final out = ZipEncoder().encode(archive);
    if (out.isEmpty) throw Exception('ZIP encoder returned nothing.');
    final safeName =
        p.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    return (
      bytes: Uint8List.fromList(out),
      fileName: '${safeName.isEmpty ? 'project' : safeName}.zip',
    );
  }

  /// Absolute on-device folder for the open project (Files tab label).
  Future<Directory?> projectPathDir() async {
    final p = project.value;
    if (p == null) return null;
    try {
      return await _ws.dirFor(p.id);
    } catch (_) {
      return null;
    }
  }

  Future<void> exportZip() async {
    final p = project.value;
    if (p == null) return;
    try {
      final built = await buildProjectZip();
      if (built == null) return;
      final saved = await ExportFile.quickExport(
        bytes: built.bytes,
        fileName: built.fileName,
        mimeType: 'application/zip',
        category: 'agent',
      );
      if (saved != null) {
        AppSnackbar.showTop('ZIP saved', saved, logHistory: false);
      }
    } catch (e) {
      AppSnackbar.showTop('prompt_export_failed'.tr, '$e');
    }
  }

  // ── Engine (same rules as chat) ──

  /// True when the selected inference mode can actually serve a request.
  /// Used to fail before creating an empty project (never leave a ghost
  /// "0 files" project behind after a model/API-key problem).
  bool _hasUsableModel() {
    try {
      final settings = Get.find<SettingsController>();
      if (settings.inferenceMode.value == 'cloud') {
        final cloud = Get.find<CloudService>();
        return cloud.isReadyForGeneration;
      }
      return Get.find<InferenceService>().isModelLoaded.value;
    } catch (_) {
      return false;
    }
  }

  String get _noModelMessage {
    try {
      final settings = Get.find<SettingsController>();
      if (settings.inferenceMode.value == 'cloud') {
        final cloud = Get.find<CloudService>();
        if (!cloud.isConfigured) {
          return 'No cloud AI model connected — tap the model pill and add an API key first.';
        }
        return 'No model selected — tap the model pill and choose one.';
      }
    } catch (_) {}
    return 'No local model loaded — load one in Explore → Local, or switch to a cloud model.';
  }

  /// Public mirror of the preflight used by the builder UI so a prompt is
  /// never cleared when the tap would only fail with "model needed".
  bool get isModelReady => _hasUsableModel();

  /// Message to show when [isModelReady] is false.
  String get modelUnavailableMessage => _noModelMessage;

  Future<String> _ask(
      {required String prompt,
      required String system,
      void Function(int chars)? onProgress,
      void Function(String partial)? onPartial}) async {
    final settings = Get.find<SettingsController>();
    // Inject extended thinking instructions.
    var sys = system;
    if (extendedThinking.value) {
      sys += '\n\nTHINKING MODE: Before writing any code, think step-by-step. '
          'Analyze requirements, consider edge cases, plan the structure, '
          'then write clean, well-organized code.';
    }
    if (webSearch.value) {
      sys += '\n\nWEB SEARCH: If you need current library versions, CDN URLs, '
          'or best practices, include them. Use well-known, stable CDN '
          'links (unpkg, cdnjs, jsdelivr) for external libraries.';
    }
    final buf = StringBuffer();
    var count = 0;
    var lastPartialMs = 0;
    liveThinking.value = '';
    _thinkingFull = '';
    void bump(String chunk) {
      buf.write(chunk);
      count += chunk.length;
      // Surface pre-fence narration (thinking/plan) live in the chat
      // activity card. Once the ```files fence starts, freeze at the
      // last pre-fence text.
      try {
        final soFar = buf.toString();
        final fenceIdx = soFar.indexOf('```');
        if (fenceIdx < 0) {
          final cleaned = soFar
              .replaceAll(RegExp(r'<[^>]+>'), ' ')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
          if (cleaned.isNotEmpty) {
            // Models that stream raw code (no fence yet) would flood
            // the thinking view with CSS/JS garbage. Only narration
            // counts as thinking: if the recent tail is brace-heavy
            // code, keep the last real narration frozen.
            final tailStart = cleaned.length > 600 ? cleaned.length - 600 : 0;
            final tail = cleaned.substring(tailStart);
            var braces = 0;
            for (var i = 0; i < tail.length; i++) {
              if (tail[i] == '{' || tail[i] == '}') braces++;
            }
            if (braces < 3) {
              liveThinking.value = cleaned.length > 600
                  ? '…${cleaned.substring(cleaned.length - 600)}'
                  : cleaned;
              // Keep the FULL text (bounded) for the timeline step.
              _thinkingFull = cleaned.length > 12000
                  ? cleaned.substring(cleaned.length - 12000)
                  : cleaned;
            }
          }
        }
      } catch (_) {}
      try {
        onProgress?.call(count);
      } catch (_) {}
      // Throttled live-flush hook for streaming file preview (~2/sec).
      if (onPartial != null) {
        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - lastPartialMs >= 500) {
          lastPartialMs = now;
          try {
            onPartial(buf.toString());
          } catch (_) {}
        }
      }
    }

    try {
      if (settings.inferenceMode.value == 'cloud') {
        final cloud = Get.find<CloudService>();
        if (!cloud.isConfigured) {
          throw Exception(
              'No AI model connected — tap the model pill and add a cloud API key, or switch to a local model.');
        }
        if (!cloud.hasModel) {
          throw Exception(
              'No model selected — tap the model pill and choose a model first.');
        }
        await for (final chunk in cloud.streamMessage(
          [
            {'role': 'system', 'content': sys},
            {'role': 'user', 'content': prompt},
          ],
          temperature: settings.temperature.value,
          maxTokens:
              settings.autoTuneParams.value ? null : settings.maxTokens.value,
          imageBase64: attachedImage.value,
          // Classic generation never advertises tools (models that
          // call them would block on approval dialogs). AgentMode
          // runs take the AgentRunner path in _agentBuild instead.
          includeTools: false,
        )) {
          if (_cancelled) break;
          await _waitIfPaused();
          if (_cancelled) break;
          bump(chunk);
        }
      } else {
        final inference = Get.find<InferenceService>();
        if (!inference.isModelLoaded.value) {
          throw Exception(
              'No local model loaded — load one in Explore → Local, or switch to Cloud mode.');
        }
        await inference.generate(
          prompt: prompt,
          systemPrompt: system,
          source: 'agent',
          onToken: bump,
        );
      }
      
      final out = buf.toString().trim();
      if (out.isEmpty) throw Exception('The model returned nothing.');
      
      // Update token tracking (heuristic: 4 chars = 1 token)
      final tokens = (out.length / 4).round();
      lastRequestTokens.value = tokens;
      totalTokensUsed.value += tokens;
      
      return out;
    } finally {
      // Deep-detail: the model's full pre-code thinking (plan,
      // reasoning, narration) becomes a permanent timeline step —
      // tap it in Chat to read everything it considered.
      try {
        var full = _thinkingFull.trim();
        // Cut any code payload the model appended without a fence
        // (raw {"files":…} JSON / HTML) — thinking steps stay prose.
        for (final marker in ['```', '{"files"', '{"path"', '<!DOCTYPE']) {
          final idx = full.indexOf(marker);
          if (idx > 0) full = full.substring(0, idx).trim();
        }
        if (full.length > 200) {
          step('thinking', full);
        }
      } catch (_) {}
      _thinkingFull = '';
      liveThinking.value = '';
    }
  }

  /// Magic Wand: Auto-Polish the UI
  Future<void> autoPolish() async {
    final p = project.value;
    if (p == null || generating.value || fixing.value || stopping.value) return;
    if (!_hasUsableModel()) {
      lastError.value = _noModelMessage;
      AppSnackbar.showTop('Model needed', _noModelMessage, logHistory: false);
      return;
    }
    
    generating.value = true;
    _cancelled = false; stopping.value = false;
    lastError.value = null;
    currentTraceId = newTraceId();
    
    _say('user', '🪄 Auto-Polish: Refine UI styles and alignment');
    _say('activity', '');
    buildStatus.value = 'Polishing UI…';
    _beginSteps();
    step('thinking', 'Analyzing UI for refinements…');

    try {
      final beforeCp = await _ws.saveCheckpoint(p.id, label: 'Before auto-polish');
      final projContext = await _projectContext(p.id);
      
      final raw = await _ask(
        prompt: 'Refine and polish the UI of the "${p.name}" ${p.framework} project. '
            'Focus on: fixing inconsistent spacing/padding, improving color contrast, '
            'refining typography, adding subtle transitions/animations, and ensuring '
            'perfect alignment. Keep the core logic and features identical.\n\n'
            'CURRENT FILES:\n$projContext\n\n'
            'Return a files-JSON object with ONLY the polished files (complete new contents).',
        system: '${webSystemPrompt(
          framework: p.framework, 
          brandIdentity: brandIdentity,
          library: selectedLibrary.value,
          designSystem: selectedDesignSystem.value,
        )}\n'
            'You are a senior UI/UX engineer. Your goal is to make the design "lovable".',
        onProgress: (n) => _streamStatus('Polishing', n),
        onPartial: (buf) => unawaited(_flushPartial(buf, p.id)),
      );

      if (_cancelled) {
        try {
          await _ws.rollbackToCheckpoint(p.id, beforeCp);
          await refreshFiles();
          _touch();
        } catch (_) {}
        return;
      }

      final truncated = <String>[];
      final parsed = _parseChecked(raw, truncated);
      
      pendingChanges.clear();
      final currentFiles = await _projectContents(p.id);
      for (final f in parsed) {
        final old = currentFiles[f.path] ?? '';
        pendingChanges[f.path] = {'old': old, 'new': f.content};
      }
      
      if (pendingChanges.isNotEmpty) {
        reviewingChanges.value = true;
        term('✓ UI polished — review the refinements');
        step('done', 'UI polished — ready for review.');
      } else {
        term('! no refinements needed');
        step('done', 'No refinements needed.');
      }
      
      _snapshotActivity();
      final summary = buildTaskCompletionSummary(
        userPrompt: 'Polish and refine UI styling',
        files: parsed,
        diffs: pendingChanges,
        thinkingText: _thinkingFull,
      );
      _say('assistant', summary);
      _markLastAssistantWithBuild();

    } catch (e) {
      lastError.value = '$e';
      term('✗ polish failed: $e');
      step('error', 'Polish failed.');
    } finally {
      _clearStreaming();
      generating.value = false;
      buildStatus.value = null;
    }
  }

  void _log(String message, Object e) {
    try {
      Get.find<AppLogService>().warning(
        message,
        details: '$e',
        category: LogCategory.chat,
      );
    } catch (_) {}
  }

  List<AgentProject> projectsOf() => _ws.projects.toList();

  @override
  void onClose() {
    try {
      Get.find<PreviewServerService>().stop();
    } catch (_) {}
    try {
      Get.find<DevServerManager>().stopAll();
    } catch (_) {}
    try {
      Get.find<CliManagerService>().killAllLaunched();
    } catch (_) {}
    activeCliId.value = null;
    super.onClose();
  }
}
