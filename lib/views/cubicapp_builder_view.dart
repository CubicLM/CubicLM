/// CubicApp Builder — Android-only app builder (Toolkit).
///
/// Pick a template → a complete, buildable starter appears instantly (no AI
/// or API key needed) → describe changes in chat to let AI rewrite files →
/// build + install a real APK on this device. Projects persist locally and
/// can be reopened from the gallery, exactly like CubicWeb Builder.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Directory, File, Platform;

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../controllers/settings_controller.dart';
import '../core/colors.dart';
import '../services/app_log_service.dart';
import '../services/app_storage.dart';
import '../services/cloud_service.dart';
import '../services/cubicapp/cubicapp_build_service.dart';
import '../services/cubicapp/cubicapp_project_store.dart';
import '../services/cubicapp/cubicapp_templates.dart';
import '../services/hive_service.dart';
import '../services/inference_service.dart';
import '../services/local_image_service.dart';
import '../services/screen_capture_service.dart';
import '../services/terminal/ansi_parser.dart';
import '../services/web_fetch_service.dart';
import '../services/web_search_service.dart';
import '../services/sandbox/apk_installer_service.dart';
import '../services/sandbox/sandbox_manager.dart';
import '../theme/design_tokens.dart';
import 'chat/template_sheets.dart' show showAddToChatSheet;
import '../utils/app_snackbar.dart';
import '../utils/export_file.dart';
import '../utils/syntax_highlight.dart';
import '../widgets/app_ui.dart';
import '../widgets/model_switcher_sheet.dart';
import 'agent/live_preview.dart';
import 'cubicapp/cubicapp_asset_builder.dart';
import 'cubicapp/cubicapp_dependency_updates_view.dart';
import 'cubicapp/cubicapp_file_tree.dart';
import 'cubicapp/cubicapp_logcat_view.dart';
import 'cubicapp/cubicapp_manifest_editor.dart';
import 'cubicapp/cubicapp_room_designer.dart';
import 'cubicapp/cubicapp_api_generator.dart';
import 'cubicapp/cubicapp_firebase_setup.dart';
import 'cubicapp/cubicapp_test_generator.dart';
import 'cubicapp/cubicapp_privacy_generator.dart';
import 'cubicapp/cubicapp_sensor_simulator.dart';
import 'cubicapp/cubicapp_adb_manager.dart';
import 'cubicapp/cubicapp_ai_refactor.dart';
import 'cubicapp/cubicapp_vector_studio.dart';
import 'cubicapp/cubicapp_i18n_translator.dart';
import 'cubicapp/cubicapp_git_manager.dart';
import 'cubicapp/cubicapp_ci_dashboard.dart';
import 'cubicapp/cubicapp_crashlytics_view.dart';
import 'cubicapp/cubicapp_module_generator.dart';
import 'cubicapp/cubicapp_widget_studio.dart';
import 'cubicapp/cubicapp_runtime_stream.dart';

class CubicAppBuilderView extends StatefulWidget {
  const CubicAppBuilderView({super.key});

  @override
  State<CubicAppBuilderView> createState() => _CubicAppBuilderViewState();
}

class _CubicAppBuilderViewState extends State<CubicAppBuilderView> {
  final _promptCtrl = TextEditingController();
  final _chatScroll = ScrollController();
  final _chatMsgs = <_ChatMsg>[].obs;
  final _generatedFiles = <String, String>{}.obs;
  final _generating = false.obs;
  final _selectedTemplate = Rxn<CubicAppTemplate>();
  final _tab = 'chat'.obs; // chat (home) | preview | files | console
  String? _openFile;
  bool _editingFile = false;
  TextEditingController? _editCtrl;
  final _expandedFolders = <String>{};

  // ── Project identity + persistence ──────────────────────────────────
  final _project = Rxn<CubicAppProject>();
  final _recent = <CubicAppProject>[].obs;
  final _lastError = RxnString();
  final _streamChars = 0.obs;
  final _streamingText = ''.obs;
  Map<String, String>? _previousFilesBackup;
  bool _cancelRequested = false;
  String _lastPrompt = '';
  final _attachedFiles = <String>[].obs;
  DateTime? _genStartTime;

  // ── CubicWeb-parity chat/build state ────────────────────────────
  final _queue = <String>[].obs;
  final _paused = false.obs;
  bool _pendingBuildRetry = false;
  final _lastBuildError = RxnString();

  /// Parsed errors from the last failed build (diagnosis strip).
  final _lastBuildErrors = <CubicAppBuildError>[];

  /// Automatic AI fix rounds used for the current failure (max 3).
  int _buildFixRounds = 0;
  bool _viewerWrap = true;
  String? _installedFor;
  bool _launched = false;
  String? _previewShotPath;
  bool _capturing = false;
  final _speech = stt.SpeechToText();
  bool _isListening = false;

  void _toggleVoice() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
    } else {
      final available = await _speech.initialize();
      if (available) {
        if (mounted) setState(() => _isListening = true);
        _speech.listen(onResult: (result) {
          if (mounted) {
            setState(() {
              _promptCtrl.text = result.recognizedWords;
              if (result.finalResult) {
                _isListening = false;
              }
            });
          }
        });
      } else {
        AppSnackbar.showTop('Error', 'Speech recognition unavailable');
      }
    }
  }

  // ── On-device APK build state ─────────────────────────────────────
  bool _building = false;
  String _buildStatus = 'idle'; // idle | building | success | failed
  String _buildLog = '';
  String? _builtApk;
  String? _builtAab;
  void Function()? _buildSheetRefresh;

  CubicAppProjectStore get _store =>
      Get.isRegistered<CubicAppProjectStore>()
          ? Get.find<CubicAppProjectStore>()
          : Get.put(CubicAppProjectStore());

  @override
  void initState() {
    super.initState();
    AppLogService.trackScreen('CubicApp Builder');
    // The send button must react to typing, not only to Rx changes.
    _promptCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    _loadRecent();
  }

  @override
  void dispose() {
    _persist();
    _promptCtrl.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  /// Merges files produced by the helper sheets (manifest, assets, Room,
  /// Retrofit, Firebase, tests…) and saves the project immediately.
  void _mergeGeneratedFiles(Map<String, String> newFiles) {
    _generatedFiles.addAll(newFiles);
    _persist();
  }

  Future<void> _loadRecent() async {
    try {
      _recent.assignAll(await _store.listProjects());
    } catch (_) {}
  }

  /// Saves the open project (files + identity) to local storage.
  Future<void> _persist() async {
    final p = _project.value;
    if (p == null) return;
    p.files = Map<String, String>.from(_generatedFiles);
    try {
      await _store.save(p);
      // Chat transcript persists per project (CubicWeb parity) so
      // reopening a project keeps its conversation.
      if (Get.isRegistered<HiveService>()) {
        final msgs = _chatMsgs.length > 200
            ? _chatMsgs.sublist(_chatMsgs.length - 200)
            : _chatMsgs.toList();
        await Get.find<HiveService>().setSetting('cubicapp_chat_${p.id}',
            msgs.map((m) => m.toMap()).toList());
      }
    } catch (_) {}
  }

  void _loadChatFor(String projectId) {
    try {
      if (!Get.isRegistered<HiveService>()) return;
      final raw = Get.find<HiveService>()
              .getSetting<List>('cubicapp_chat_$projectId') ??
          const [];
      final msgs =
          raw.whereType<Map>().map(_ChatMsg.fromMap).toList();
      if (msgs.isNotEmpty) _chatMsgs.assignAll(msgs);
    } catch (_) {}
  }

  // ─── AI generation ──────────────────────────────────────────────────

  /// Creates a complete, buildable Android project from a template with no
  /// AI call at all — the builder is useful even before a model is connected.
  Future<void> _createFromTemplate(CubicAppTemplate t,
      {bool announce = true}) async {
    final rawName = t.id == 'ai_generate' ? 'Untitled App' : t.name;
    final appId = await _uniqueAppId(rawName);
    final files = buildCubicAppProject(
        template: t, appId: appId, appName: rawName);
    final project = CubicAppProject(
      id: 'app_${DateTime.now().millisecondsSinceEpoch}',
      name: rawName,
      appId: appId,
      templateId: t.id,
      updatedAt: DateTime.now(),
      files: files,
    );
    _project.value = project;
    _selectedTemplate.value = t;
    _generatedFiles.assignAll(files);
    _chatMsgs.clear();
    _openFile = null;
    _builtApk = null;
    _buildLog = '';
    _buildStatus = 'idle';
    _lastBuildError.value = null;
    _installedFor = null;
    _buildFixRounds = 0;
    _lastBuildErrors.clear();
    _launched = false;
    _previewShotPath = null;
    _lastError.value = null;
    _tab.value = 'chat';
    await _persist();
    unawaited(_loadRecent());
    _chatMsgs.add(_ChatMsg(
        role: 'assistant',
        text:
            '${t.name} starter is ready — ${files.length} files, package $appId.\n\n'
            'Describe what to change below, or tap the hammer icon to build a real APK on this device.'));
    if (announce) {
      AppSnackbar.showTop('Starter ready',
          '$rawName created offline. Customize in chat or build the APK.');
    }
  }

  Future<String> _uniqueAppId(String name) async {
    final base = cubicAppIdForName(name);
    try {
      final existing = (await _store.listProjects())
          .map((p) => p.appId)
          .toSet();
      if (!existing.contains(base)) return base;
      var i = 2;
      while (existing.contains('$base$i')) {
        i++;
      }
      return '$base$i';
    } catch (_) {
      return base;
    }
  }

  Future<void> _openSavedProject(CubicAppProject p) async {
    final templates = cubicAppTemplates();
    final template = templates.firstWhere((t) => t.id == p.templateId,
        orElse: () => templates.firstWhere((t) => t.id == 'ai_generate'));
    _project.value = p;
    _selectedTemplate.value = template;
    _generatedFiles.assignAll(p.files);
    _chatMsgs.clear();
    _loadChatFor(p.id);
    _openFile = null;
    _builtApk = null;
    _buildLog = '';
    _buildStatus = 'idle';
    _lastBuildError.value = null;
    _installedFor = null;
    _buildFixRounds = 0;
    _lastBuildErrors.clear();
    _launched = false;
    _previewShotPath = null;
    _lastError.value = null;
    _tab.value = 'chat';
  }

  Future<void> _backToGallery() async {
    await _persist();
    _project.value = null;
    _selectedTemplate.value = null;
    _generatedFiles.clear();
    _chatMsgs.clear();
    _openFile = null;
    _builtApk = null;
    _buildLog = '';
    _buildStatus = 'idle';
    _lastBuildError.value = null;
    _installedFor = null;
    _buildFixRounds = 0;
    _lastBuildErrors.clear();
    _launched = false;
    _previewShotPath = null;
    _lastError.value = null;
    await _loadRecent();
  }

  Future<void> _deleteSavedProject(CubicAppProject p) async {
    await _store.delete(p.id);
    if (_project.value?.id == p.id) {
      _project.value = null;
      _selectedTemplate.value = null;
      _generatedFiles.clear();
    }
    await _loadRecent();
  }

  /// Returns a user-facing reason generation cannot start, or null.
  String? _modelProblem() {
    final settings = Get.find<SettingsController>();
    if (settings.inferenceMode.value == 'cloud') {
      final cloud = Get.find<CloudService>();
      if (!cloud.isConfigured) {
        return 'No cloud AI model connected — add an API key first.';
      }
      if (!cloud.hasModel) return 'No model selected — choose one first.';
      return null;
    }
    if (!Get.find<InferenceService>().isModelLoaded.value) {
      return 'No local model loaded — load one in Explore → Local, or switch to cloud.';
    }
    return null;
  }

  /// Short label for the composer model pill — mirrors CubicWeb Builder's
  /// `builderModelLabel()` so both builders read identically.
  String _modelLabel() {
    try {
      final settings = Get.find<SettingsController>();
      if (settings.inferenceMode.value == 'cloud') {
        final m = settings.selectedCloudModelName;
        if (m.isEmpty) return 'Cloud';
        final short = m.contains('/') ? m.split('/').last : m;
        return short.length > 18 ? '${short.substring(0, 18)}…' : short;
      }
      final inf = Get.find<InferenceService>();
      final img = Get.find<LocalImageService>();
      final name = inf.isModelLoaded.value
          ? inf.loadedModelName.value
          : img.isModelLoaded.value
              ? img.loadedModelName.value
              : '';
      if (name.isEmpty) return 'Local';
      final stripped = name.replaceAll(
          RegExp(r'\.(gguf|litertlm|safetensors)$', caseSensitive: false), '');
      return stripped.length > 14 ? '${stripped.substring(0, 14)}…' : stripped;
    } catch (_) {
      return 'Model';
    }
  }

  void _stopGeneration() {
    _cancelRequested = true;
    _paused.value = false;
  }

  /// Holds the stream at the next chunk while paused (cloud path;
  /// on-device generation cannot be paused mid-token).
  Future<void> _waitIfPaused() async {
    while (_paused.value && !_cancelRequested) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }

  /// Live web grounding before generation (best-effort): search
  /// snippets + top page, appended to the system prompt. Returns
  /// '' when offline/empty or for build-fix prompts (error dumps
  /// don't benefit from research and would only slow the fix).
  Future<String> _collectResearch(String prompt) async {
    if (prompt.startsWith('The last Gradle build failed')) return '';
    try {
      final result = await WebSearchService.search(prompt, maxResults: 5);
      if (!result.ok) return '';
      final buf = StringBuffer('\n\n${result.buildContextBlock()}');
      final page = await WebFetchService.fetchAsText(result.hits.first.url)
          .timeout(const Duration(seconds: 10), onTimeout: () => null);
      if (page != null && page.trim().isNotEmpty) {
        final clipped = page.length > 3000 ? page.substring(0, 3000) : page;
        buf.writeln('\nTop source ${result.hits.first.url}:\n$clipped');
      }
      if (mounted) {
        _chatMsgs.add(_ChatMsg(
            role: 'assistant',
            text:
                'Researched live sources: ${result.hits.take(2).map((h) => h.title).join(' · ')}'));
      }
      return buf.toString();
    } catch (_) {
      return '';
    }
  }

  /// Send entry point: queues while a generation is running
  /// (drained in order afterwards), mirroring CubicWeb Builder.
  Future<void> _generate() async {
    final prompt = _promptCtrl.text.trim();
    if (prompt.isEmpty) return;
    if (_generating.value) {
      _queue.add(prompt);
      _promptCtrl.clear();
      return;
    }
    await _generateNow(prompt);
    while (mounted && _queue.isNotEmpty) {
      final next = _queue.removeAt(0);
      _promptCtrl.text = next;
      await _generateNow(next);
    }
  }

  Future<bool> _generateNow(String prompt) async {

    // No project yet → start from the blank/AI starter, then keep going.
    if (_project.value == null) {
      await _createFromTemplate(
        cubicAppTemplates().firstWhere((t) => t.id == 'ai_generate'),
        announce: false,
      );
    }
    final template = _selectedTemplate.value;
    final project = _project.value;
    if (template == null || project == null) return false;

    // Preflight BEFORE clearing the field, so a missing key never eats the
    // prompt the user just typed.
    final problem = _modelProblem();
    if (problem != null) {
      _lastError.value = problem;
      AppSnackbar.showTop('Model needed', problem, type: 'error');
      if (!mounted) return false;
      showModelSwitcherSheet(context);
      return false;
    }

    _lastPrompt = prompt;
    _promptCtrl.clear();
    _lastError.value = null;

    String userMsgText = prompt;
    if (_attachedFiles.isNotEmpty) {
      userMsgText += '\n\n📁 **Attached Files:** ${_attachedFiles.join(', ')}';
      _attachedFiles.clear();
    }

    _chatMsgs.add(_ChatMsg(role: 'user', text: userMsgText));
    _generating.value = true;
    _cancelRequested = false;
    _paused.value = false;
    _streamChars.value = 0;
    _streamingText.value = '';
    _genStartTime = DateTime.now();
    _tab.value = 'chat';

    try {
      final research = await _collectResearch(prompt);
      final sysBase = project.mainActivityPath == null
          ? _buildSystemPrompt(template, prompt)
          : _buildModifyPrompt(project, prompt);
      final sys = '$sysBase$research';
      final settings = Get.find<SettingsController>();
      final buf = StringBuffer();

      if (settings.inferenceMode.value == 'cloud') {
        final cloud = Get.find<CloudService>();
        await for (final chunk in cloud.streamMessage([
          {'role': 'system', 'content': sys},
          {'role': 'user', 'content': prompt},
        ],
            temperature: settings.temperature.value,
            maxTokens: settings.autoTuneParams.value
                ? null
                : settings.maxTokens.value,
            // Chat-driven edits are not an agent loop: never offer tools.
            includeTools: false)) {
          if (_cancelRequested) break;
          await _waitIfPaused();
          if (_cancelRequested) break;
          buf.write(chunk);
          _streamChars.value = buf.length;
          _streamingText.value = buf.toString();
        }
      } else {
        final inference = Get.find<InferenceService>();
        await inference.generate(
          prompt: prompt,
          systemPrompt: sys,
          source: 'cubicapp',
          onToken: (t) {
            if (_cancelRequested) return;
            buf.write(t);
            _streamChars.value = buf.length;
            _streamingText.value = buf.toString();
          },
        );
      }

      if (_cancelRequested) {
        _chatMsgs.add(_ChatMsg(
            role: 'assistant',
            text: 'Generation stopped — your project was left unchanged.'));
        return false;
      }

      final raw = buf.toString().trim();
      if (raw.isEmpty) {
        throw Exception(
            'The model returned nothing. Try again or pick another model.');
      }

      final aiFiles = parseAiGeneratedFiles(raw);
      if (aiFiles.isEmpty) {
        throw Exception(
            'No usable files found in the AI reply, so nothing was changed. '
            'Retry, or use a model that follows JSON output better.');
      }
      // Toolchain files stay canonical — the on-device build pins them.
      aiFiles.removeWhere((path, _) =>
          path == 'settings.gradle.kts' || path == 'local.properties');

      _previousFilesBackup = Map<String, String>.from(project.files);
      final allFiles = <String, String>{...project.files, ...aiFiles};
      _generatedFiles.assignAll(allFiles);
      project.files = Map<String, String>.from(allFiles);

      // "AI Generate" projects get a real name once we know the idea.
      if (project.templateId == 'ai_generate' &&
          project.name == 'Untitled App') {
        _renameProject(cubicAppNameFromPrompt(prompt));
      }
      await _persist();
      unawaited(_loadRecent());

      final changed = aiFiles.keys.toList()..sort();
      final summary = StringBuffer(
          'Updated ${changed.length} file(s) — ${allFiles.length} total.\n\n');
      for (final f in changed) {
        summary.writeln('  $f');
      }
      summary.write('\nTap the hammer icon to build the APK on this device.');
      _chatMsgs.add(_ChatMsg(
        role: 'assistant',
        text: summary.toString(),
        updatedFiles: changed,
      ));
      _tab.value = 'preview';
      if (_pendingBuildRetry) {
        _pendingBuildRetry = false;
        await _buildOnDevice(manual: false);
      }
      return true;
    } catch (e) {
      final message = _friendlyError(e);
      _lastError.value = message;
      _chatMsgs.add(_ChatMsg(role: 'assistant', text: 'Error: $message'));
      AppSnackbar.showTop('Generation failed', message, type: 'error');
      return false;
    } finally {
      _generating.value = false;
      _streamChars.value = 0;
      _streamingText.value = '';
      _scrollChat();
    }
  }

  String _friendlyError(Object error) {
    final raw = error.toString().replaceFirst('Exception: ', '');
    final lower = raw.toLowerCase();
    if (lower.contains('429') || lower.contains('rate limit')) {
      return 'Rate limited — wait a moment and try again.';
    }
    if (lower.contains('timeout') || lower.contains('timed out')) {
      return 'The model stopped responding — check your connection and retry.';
    }
    if (lower.contains('401') ||
        lower.contains('403') ||
        lower.contains('unauthorized')) {
      return 'API key issue — check your provider settings.';
    }
    if (lower.contains('socket') || lower.contains('network')) {
      return 'Network error — check your internet connection.';
    }
    return raw.length > 220 ? '${raw.substring(0, 220)}…' : raw;
  }

  /// Updates the display name plus the user-visible label in the manifest.
  void _renameProject(String name) {
    final p = _project.value;
    if (p == null || name.trim().isEmpty) return;
    p.name = name.trim();
    const manifestPath = 'app/src/main/AndroidManifest.xml';
    final manifest = _generatedFiles[manifestPath];
    if (manifest != null) {
      _generatedFiles[manifestPath] = manifest.replaceFirst(
          RegExp(r'android:label="[^"]*"'), 'android:label="${p.name}"');
    }
    _generatedFiles['README.md'] = '# ${p.name}\n\nGenerated by CubicApp Builder.\n';
    _persist();
  }

  /// Iterative edit prompt: the model sees the current sources and returns
  /// only the files it wants to add or replace.
  String _buildModifyPrompt(CubicAppProject project, String userPrompt) {
    final buffer = StringBuffer()
      ..writeln('You are CubicApp Builder, an Android (Kotlin) app editor.')
      ..writeln('App name: ${project.name}')
      ..writeln('applicationId / Kotlin package: ${project.appId}')
      ..writeln('The project builds with Gradle on-device (API 34, AndroidX, '
          'Material 3, Jetpack Compose and RecyclerView available).')
      ..writeln('\nCURRENT PROJECT FILES:');
    final paths = project.files.keys.toList()..sort();
    var budget = 42000;
    for (final path in paths) {
      if (budget <= 0) break;
      // Skip CI/metadata; the model only needs sources and resources.
      if (path.startsWith('.github/') ||
          path == 'README.md' ||
          path == '.gitignore' ||
          path.endsWith('proguard-rules.pro')) {
        continue;
      }
      final content = project.files[path] ?? '';
      final clipped = content.length > 14000
          ? '${content.substring(0, 14000)}\n// …truncated…'
          : content;
      buffer.writeln('\n=== $path ===\n$clipped');
      budget -= clipped.length;
    }
    buffer
      ..writeln('\nUSER REQUEST: $userPrompt')
      ..writeln('\nRULES:')
      ..writeln('1. Reply with ONLY {"files":[{"path":"…","content":"…"}]}.')
      ..writeln('2. Include the COMPLETE content of every file you add or '
          'change; unchanged files are kept automatically.')
      ..writeln('3. Keep the Kotlin package ${project.appId} and the existing '
          'file paths. New Kotlin files go under '
          'app/src/main/java/${project.appId.replaceAll('.', '/')}/.')
      ..writeln('4. Every R.layout / R.id you reference must exist in a layout '
          'XML you also return. Code must compile with Kotlin 1.9 / API 34.')
      ..writeln('5. Do not return build.gradle.kts or settings.gradle.kts.');
    return buffer.toString();
  }

  String _buildSystemPrompt(CubicAppTemplate template, String userPrompt) {
    final appId = _project.value?.appId ?? 'com.cubicapp.generated';
    final pkgPath = appId.replaceAll('.', '/');
    return '''You are CubicApp Builder, an Android project generator.

TEMPLATE: ${template.name}
${template.systemPrompt}

USER REQUEST: $userPrompt

RULES:
1. Generate ALL project files in JSON format:
{"files":[{"path":"relative/path","content":"file content"}]}

2. Include complete, buildable Kotlin/Android code with package $appId.
3. Files MUST include at least:
   - app/src/main/java/$pkgPath/MainActivity.kt
   - app/src/main/res/layout/activity_main.xml (if needed)
4. Use Material Design 3 components (Compose, RecyclerView and AndroidX are available).
5. Every R.layout / R.id you reference must exist in a layout XML you also return.
6. Do NOT include build system files (build.gradle, etc.) — those are provided.

Output ONLY the JSON block. No explanation needed.''';
  }

  void _scrollChat() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScroll.hasClients) {
        _chatScroll.animateTo(_chatScroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut);
      }
    });
  }

  // ─── Export as ZIP ──────────────────────────────────────────────────

  Future<void> _exportZip() async {
    if (_generatedFiles.isEmpty) {
      AppSnackbar.showTop('No files to export', 'Generate a project first.');
      return;
    }
    try {
      final archive = Archive();
      for (final entry in _generatedFiles.entries) {
        final bytes = utf8.encode(entry.value);
        archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
      }
      final out = ZipEncoder().encode(archive);
      if (out.isEmpty) throw Exception('ZIP encoder returned nothing.');

      final stamp = DateTime.now().millisecondsSinceEpoch;
      final name = 'cubicapp_$stamp.zip';
      await ExportFile.quickExport(
        bytes: Uint8List.fromList(out),
        fileName: name,
        mimeType: 'application/zip',
        category: 'cubicapp',
      );
      AppSnackbar.showTop('Exported', '$name saved successfully.');
    } catch (e) {
      AppSnackbar.showTop('Export failed', '$e');
    }
  }

  // ─── On-device build + install ─────────────────────────────────────

  CubicAppBuildService get _buildService =>
      Get.isRegistered<CubicAppBuildService>()
          ? Get.find<CubicAppBuildService>()
          : Get.put(CubicAppBuildService());

  ApkInstallerService get _apkInstaller =>
      Get.isRegistered<ApkInstallerService>()
          ? Get.find<ApkInstallerService>()
          : Get.put(ApkInstallerService());

  /// Clear guidance instead of a confusing failure when the on-device
  /// Android toolchain (PRoot sandbox) is not installed yet.
  bool _runtimeReady() {
    if (Get.isRegistered<SandboxManager>()) return true;
    const message =
        'The Android build runtime is not installed. Open Toolkit → Runtime '
        '& Toolchains and install it first — the Gradle build runs inside it.';
    setState(() {
      _buildStatus = 'failed';
      _buildLog = message;
    });
    AppSnackbar.showTop('Runtime needed', message, type: 'error');
    return false;
  }

  String _summarizeBuildError(CubicAppBuildResult result) {
    final buf = <String>[];
    final errs = result.errors.take(3).join('\n');
    if (errs.isNotEmpty) buf.add(errs);
    final log = result.log;
    // The actionable section — a bare stack-trace tail (the old
    // behavior) rarely tells the model what to actually change.
    final wi = log.indexOf('* What went wrong:');
    if (wi >= 0) {
      var end = log.indexOf('* Try:', wi);
      if (end < 0) end = log.indexOf('BUILD FAILED', wi);
      if (end < 0 || end > wi + 1800) end = wi + 1800;
      if (end > log.length) end = log.length;
      buf.add(log.substring(wi, end).trim());
    }
    final tail = log.length > 1200 ? log.substring(log.length - 1200) : log;
    buf.add(tail);
    final joined = buf.join('\n').trim();
    return joined.isEmpty ? 'Build failed — see Console tab.' : joined;
  }

  /// Sends the build failure to the AI and rebuilds when the fix
  /// lands. Automatic fixing iterates up to 3 rounds (reset by a
  /// manual build or a success) so multi-error failures converge
  /// without the user re-tapping each time. [onlyErrors] limits the
  /// fix prompt to one diagnosed category.
  void _fixBuildWithAi({List<CubicAppBuildError>? onlyErrors}) {
    final err = (onlyErrors != null && onlyErrors.isNotEmpty)
        ? onlyErrors.map((e) => e.toString()).join('\n')
        : _lastBuildError.value;
    if (err == null || err.isEmpty) return;
    if (_buildFixRounds >= 3) {
      AppSnackbar.showTop(
        'Auto-fix paused',
        'Stopped after 3 automatic fix rounds. Review the Console '
        'log, fix manually, or describe the change you want.',
        type: 'error',
      );
      return;
    }
    _buildFixRounds++;
    _pendingBuildRetry = true;
    _promptCtrl.text =
        'The last Gradle build failed (auto-fix round '
        '$_buildFixRounds of 3). Fix the project files so the build '
        'succeeds. Return only the corrected files.\n\nBuild error:\n```\n'
        '${err.length > 2800 ? err.substring(0, 2800) : err}\n```';
    _tab.value = 'chat';
    _generate();
  }

  Future<void> _buildOnDevice({bool manual = true}) async {
    if (_generatedFiles.isEmpty || _building) return;
    if (!_runtimeReady()) {
      _tab.value = 'console';
      return;
    }
    setState(() {
      _building = true;
      _buildStatus = 'building';
      _buildLog = '';
      _builtApk = null;
      _lastBuildError.value = null;
      _lastBuildErrors.clear();
      if (manual) _buildFixRounds = 0;
    });
    _tab.value = 'console';
    _showBuildSheet();
    final result = await _buildService
        .buildOnDevice(Map<String, String>.from(_generatedFiles));
    if (!mounted) return;
    setState(() {
      _building = false;
      _buildStatus = result.success ? 'success' : 'failed';
      _buildLog = result.log;
      _builtApk = result.apkPath;
      _lastBuildError.value =
          result.success ? null : _summarizeBuildError(result);
      _lastBuildErrors
        ..clear()
        ..addAll(result.errors);
      if (result.success) _buildFixRounds = 0;
    });
    _buildSheetRefresh?.call();
    AppSnackbar.showTop(
      result.success ? 'APK ready' : 'Build failed',
      result.success
          ? 'Install it on this device or share the APK.'
          : (result.errors.isNotEmpty
              ? result.errors.first.toString()
              : 'Read the Gradle log in the Console tab.'),
      type: result.success ? 'success' : 'error',
    );
  }

  Future<void> _buildAabOnDevice() async {
    if (_generatedFiles.isEmpty || _building) return;
    if (!_runtimeReady()) {
      _tab.value = 'console';
      return;
    }
    setState(() {
      _building = true;
      _buildStatus = 'building';
      _buildLog = 'Running gradle :app:bundleDebug…';
      _lastBuildError.value = null;
      _lastBuildErrors.clear();
      _buildFixRounds = 0;
    });
    _tab.value = 'console';
    final result = await _buildService
        .buildAabOnDevice(Map<String, String>.from(_generatedFiles));
    if (!mounted) return;
    setState(() {
      _building = false;
      _buildStatus = result.success ? 'success' : 'failed';
      _buildLog = result.log;
      _builtAab = result.aabPath;
      _lastBuildError.value =
          result.success ? null : _summarizeBuildError(result);
      _lastBuildErrors
        ..clear()
        ..addAll(result.errors);
      if (result.success) _buildFixRounds = 0;
    });
    AppSnackbar.showTop(
      result.success ? 'AAB ready' : 'Bundle build failed',
      result.success ? result.aabPath ?? '' : 'See the Console tab for the log.',
      type: result.success ? 'success' : 'error',
    );
  }

  /// Single entry point for every app-bar menu action.
  void _onProjectTool(String val) {
    switch (val) {
      case 'export':
        _exportZip();
        break;
      case 'logcat':
        Get.to(() => const CubicAppLogcatView());
        break;
      case 'manifest':
        const manifestKey = 'app/src/main/AndroidManifest.xml';
        final manifestXml = _generatedFiles[manifestKey] ?? '';
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => CubicAppManifestEditorSheet(
            currentManifestXml: manifestXml,
            onManifestUpdated: (newXml) {
              _generatedFiles[manifestKey] = newXml;
              _persist();
            },
          ),
        );
        break;
      case 'assets':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => CubicAppAssetBuilderSheet(
            projectFiles: _generatedFiles,
            onFilesGenerated: _mergeGeneratedFiles,
          ),
        );
        break;
      case 'rename':
        _showRenameDialog();
        break;
      case 'aab':
        _buildAabOnDevice();
        break;
      case 'room':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => CubicAppRoomDesignerSheet(
            onRoomFilesGenerated: _mergeGeneratedFiles,
          ),
        );
        break;
      case 'api':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => CubicAppApiGeneratorSheet(
            onApiGenerated: _mergeGeneratedFiles,
          ),
        );
        break;
      case 'firebase':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => CubicAppFirebaseSetupSheet(
            onFirebaseFilesGenerated: _mergeGeneratedFiles,
          ),
        );
        break;
      case 'test':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => CubicAppTestGeneratorSheet(
            onTestsGenerated: _mergeGeneratedFiles,
          ),
        );
        break;
      case 'privacy':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => CubicAppPrivacyGeneratorSheet(
            onPrivacyGenerated: _mergeGeneratedFiles,
          ),
        );
        break;
      case 'sensor':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => const CubicAppSensorSimulatorSheet(),
        );
        break;
      case 'module':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => CubicAppModuleGeneratorSheet(
            onModulesGenerated: _mergeGeneratedFiles,
          ),
        );
        break;
      case 'widget':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => CubicAppWidgetStudioSheet(
            onWidgetGenerated: _mergeGeneratedFiles,
          ),
        );
        break;
      case 'vector':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => CubicAppVectorStudioSheet(
            onVectorGenerated: _mergeGeneratedFiles,
          ),
        );
        break;
      case 'i18n':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => CubicAppI18nTranslatorSheet(
            onTranslationsGenerated: _mergeGeneratedFiles,
          ),
        );
        break;
      case 'refactor':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => CubicAppAiRefactorSheet(
            onRefactorRequested: (instruction) {
              _promptCtrl.text = instruction;
              _generate();
            },
          ),
        );
        break;
      case 'git':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => const CubicAppGitManagerSheet(),
        );
        break;
      case 'ci':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => const CubicAppCiDashboardSheet(),
        );
        break;
      case 'crashlytics':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => const CubicAppCrashlyticsSheet(),
        );
        break;
      case 'adb':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => const CubicAppAdbManagerSheet(),
        );
        break;
      case 'runtime_stream':
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => const CubicAppRuntimeStreamSheet(),
        );
        break;
    }
  }

  Future<void> _showRenameDialog() async {
    final p = _project.value;
    if (p == null) return;
    final ctrl = TextEditingController(text: p.name);
    final next = await Get.dialog<String>(AlertDialog(
      title: const Text('Rename app'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'App name', isDense: true),
      ),
      actions: [
        TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Get.back(result: ctrl.text.trim()),
          child: const Text('Save'),
        ),
      ],
    ));
    if (next == null || next.trim().isEmpty) return;
    setState(() => _renameProject(next));
    await _loadRecent();
  }

  void _showBuildSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          _buildSheetRefresh = () {
            if (ctx.mounted) setModalState(() {});
          };
          return _buildSheetContent(ctx);
        },
      ),
    ).whenComplete(() => _buildSheetRefresh = null);
  }

  Widget _buildSheetContent(BuildContext ctx) {
    final running = _buildStatus == 'building';
    final success = _buildStatus == 'success';
    return SafeArea(
      child: Container(
        height: MediaQuery.of(ctx).size.height * 0.72,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  success
                      ? Icons.check_circle_rounded
                      : running
                          ? LucideIcons.hammer
                          : Icons.error_outline_rounded,
                  color: success ? Colors.green : Dt.accent,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    running
                        ? 'Building APK on this device…'
                        : success
                            ? 'APK built successfully'
                            : 'Build failed',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            Text(
              running
                  ? 'Gradle is compiling your project. The first build '
                      'downloads AndroidX/AGP from Maven and can take several '
                      'minutes — later builds reuse the cache.'
                  : success
                      ? 'Install it now to test on this phone, or share the APK.'
                      : 'Read the Gradle output below, fix the project, then retry.',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5, color: Theme.of(ctx).hintColor),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SingleChildScrollView(
                  child: SelectableText.rich(
                    TextSpan(
                      style: GoogleFonts.firaCode(
                          fontSize: 10,
                          height: 1.45,
                          color: const Color(0xFFE2E8F0)),
                      children: styledLogSpans(
                        _buildLog.isEmpty
                            ? (running
                                ? 'Running gradle :app:assembleDebug…'
                                : '')
                            : _buildLog,
                        base: const Color(0xFFE2E8F0),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (success && _builtApk != null) ...[
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: Dt.accent),
                      icon: const Icon(Icons.install_mobile_rounded, size: 18),
                      label: const Text('Install on this device'),
                      onPressed: _installBuiltApk,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Share APK',
                    icon: const Icon(LucideIcons.share2),
                    onPressed: _shareBuiltApk,
                  ),
                ] else if (!running)
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(LucideIcons.refreshCw, size: 16),
                      label: const Text('Retry build'),
                      onPressed: _buildOnDevice,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _installBuiltApk() async {
    final path = _builtApk;
    if (path == null) return;
    final error = await _apkInstaller.installApkFile(path);
    if (error == null && mounted) {
      // Keep preview-card state in sync (Capture/Open enablement).
      setState(() => _installedFor = path);
    }
    AppSnackbar.showTop(
      error == null ? 'Installer opened' : 'Install failed',
      error ??
          'Confirm on your device to install, then open the app from the launcher.',
      type: error == null ? 'success' : 'error',
    );
  }

  Future<void> _shareBuiltApk() async {
    final path = _builtApk;
    if (path == null) return;
    try {
      await Share.shareXFiles([XFile(path)]);
    } catch (e) {
      AppSnackbar.showTop('Share failed', '$e', type: 'error');
    }
  }

  // ─── Build UI ───────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.bg : AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.surface : Colors.white,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, size: 20),
          onPressed: () {
            if (_project.value != null) {
              _backToGallery();
            } else {
              Get.back();
            }
          },
        ),
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Dt.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(LucideIcons.smartphone, size: 16, color: Dt.accent),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Obx(() {
                final p = _project.value;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      p?.name ?? 'CubicApp Builder',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      p == null
                          ? 'Android apps · on-device APK'
                          : '${p.appId} · ${_generatedFiles.length} files',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          color: Theme.of(context).hintColor),
                    ),
                  ],
                );
              }),
            ),
          ],
        ),
        actions: [
          Obx(() {
            if (_project.value == null) return const SizedBox.shrink();
            return IconButton(
              icon: const Icon(LucideIcons.layoutGrid, size: 18),
              tooltip: 'All projects',
              onPressed: _backToGallery,
            );
          }),
          IconButton(
            icon: const Icon(LucideIcons.hammer, size: 18),
            tooltip: 'Build APK on this device',
            onPressed: _building
                ? null
                : () {
                    if (_generatedFiles.isEmpty) {
                      AppSnackbar.showTop('Generate a project first',
                          'Pick a template, let AI write the app, then build the APK right here.');
                      return;
                    }
                    _buildOnDevice();
                  },
          ),
          // Everything else lives in one menu — seven separate icons used to
          // squeeze the app title to zero width on a phone.
          PopupMenuButton<String>(
            icon: const Icon(LucideIcons.moreVertical, size: 18),
            tooltip: 'Project tools',
            onSelected: _onProjectTool,
            itemBuilder: (ctx) => [
              const PopupMenuItem(value: 'export', child: Text('Export ZIP')),
              const PopupMenuItem(
                  value: 'logcat', child: Text('Logcat console')),
              if (_generatedFiles.isNotEmpty) ...[
                const PopupMenuItem(
                    value: 'manifest', child: Text('Manifest permissions')),
                const PopupMenuItem(
                    value: 'assets', child: Text('Theme & assets generator')),
                const PopupMenuItem(value: 'rename', child: Text('Rename app')),
                const PopupMenuItem(
                    value: 'aab', child: Text('Build AAB (Play Bundle)')),
                const PopupMenuDivider(),
                const PopupMenuItem(
                    value: 'room', child: Text('Room Database Designer')),
                const PopupMenuItem(
                    value: 'api', child: Text('JSON to Retrofit API Converter')),
                const PopupMenuItem(
                    value: 'firebase', child: Text('Firebase Cloud Backend')),
                const PopupMenuItem(
                    value: 'test', child: Text('Automated Test Generator')),
                const PopupMenuItem(
                    value: 'privacy', child: Text('Play Store Privacy Policy')),
                const PopupMenuItem(
                    value: 'sensor', child: Text('Hardware Sensor Simulator')),
                const PopupMenuDivider(),
                const PopupMenuItem(
                    value: 'module', child: Text('Feature Module Generator')),
                const PopupMenuItem(
                    value: 'widget', child: Text('Home Screen Widget Studio')),
                const PopupMenuItem(
                    value: 'vector', child: Text('Vector Asset Studio')),
                const PopupMenuItem(
                    value: 'i18n', child: Text('i18n String Translator')),
                const PopupMenuItem(
                    value: 'refactor', child: Text('AI Code Refactor')),
                const PopupMenuDivider(),
                const PopupMenuItem(value: 'git', child: Text('Git Manager')),
                const PopupMenuItem(
                    value: 'ci', child: Text('CI/CD Dashboard')),
                const PopupMenuItem(
                    value: 'crashlytics', child: Text('Crashlytics')),
                const PopupMenuItem(value: 'adb', child: Text('ADB Manager')),
                const PopupMenuItem(
                    value: 'runtime_stream', child: Text('Runtime Log Stream')),
              ],
            ],
          ),
        ],
      ),
      body: Obx(() => _project.value == null
          ? _templateGrid(context, isDark)
          : _builderScaffold(context, isDark)),
    );
  }

  // ─── Template selection grid ────────────────────────────────────────

  Widget _templateGrid(BuildContext context, bool isDark) {
    final templates = cubicAppTemplates();
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Text(
            'Build an Android app',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Tap a template to get a complete Kotlin + Material Design project instantly — no AI key needed. Then customize it in chat and build a real APK on this device.',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                height: 1.45,
                color: Theme.of(context).hintColor),
          ),
        ),
        Obx(() {
          if (_recent.isEmpty) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text('Recent projects',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 13, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 8),
              ..._recent.take(6).map((p) => _recentProjectTile(p)),
            ],
          );
        }),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text('Starter templates',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.45,
          ),
          itemCount: templates.length,
          itemBuilder: (context, i) => _templateCard(context, isDark, templates[i]),
        ),
      ],
    );
  }

  Widget _recentProjectTile(CubicAppProject p) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Dt.accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(LucideIcons.smartphone, size: 16, color: Dt.accent),
      ),
      title: Text(p.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 13, fontWeight: FontWeight.w700)),
      subtitle: Text('${p.appId} · ${p.fileCount} files',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(fontSize: 11)),
      trailing: IconButton(
        icon: const Icon(LucideIcons.trash2, size: 16),
        tooltip: 'Delete project',
        onPressed: () => _deleteSavedProject(p),
      ),
      onTap: () => _openSavedProject(p),
    );
  }

  Widget _templateCard(BuildContext context, bool isDark, CubicAppTemplate t) {
    return InkWell(
      onTap: () => _createFromTemplate(t),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surface : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Dt.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(_iconForTemplate(t.icon), size: 18, color: Dt.accent),
            ),
            const SizedBox(height: 10),
            Text(t.name,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Expanded(
              child: Text(
                t.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11, height: 1.4, color: Theme.of(context).hintColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Builder scaffold (after template selected) ─────────────────────

  Widget _builderScaffold(BuildContext context, bool isDark) {
    return Column(
      children: [
        // Tab bar
        _builderTabBar(context, isDark),
        // Content
        Expanded(
          child: Obx(() {
            switch (_tab.value) {
              case 'files':
                return _filesPane(context, isDark);
              case 'console':
                return _consolePane(context, isDark);
              case 'chat':
                return _chatPane(context, isDark);
              default:
                return _previewPane(context, isDark);
            }
          }),
        ),
        _errorBanner(context, isDark),
        // Input area
        _inputBar(context, isDark),
      ],
    );
  }

  Widget _builderTabBar(BuildContext context, bool isDark) {
    return Obx(() {
      final hasFiles = _generatedFiles.isNotEmpty;
      return Container(
        height: 44,
        color: isDark ? AppColors.surface : Colors.white,
        child: Row(
          children: [
            _tabBtn(context, 'Chat', 'chat', LucideIcons.messageSquare, isDark),
            _tabBtn(context, 'Preview', 'preview', LucideIcons.eye, isDark),
            _tabBtn(context, 'Files', 'files', LucideIcons.folderOpen, isDark,
                badge: hasFiles ? '${_generatedFiles.length}' : null),
            _tabBtn(context, 'Console', 'console', LucideIcons.terminal, isDark,
                badge: _buildStatus == 'failed' ? '!' : null),
          ],
        ),
      );
    });
  }

  Widget _tabBtn(BuildContext context, String label, String id, IconData icon,
      bool isDark,
      {String? badge}) {
    final active = _tab.value == id;
    return Expanded(
      child: InkWell(
        onTap: () => _tab.value = id,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? Dt.accent : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 14,
                  color: active ? Dt.accent : Theme.of(context).hintColor),
              const SizedBox(width: 6),
              Text(label,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active
                          ? Dt.accent
                          : Theme.of(context).hintColor)),
              if (badge != null) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: Dt.accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(badge,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: Dt.accent)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Prominent, dismissible generation error (mirrors CubicWeb Builder) so a
  /// failed build request is never just another chat bubble.
  Widget _errorBanner(BuildContext context, bool isDark) {
    return Obx(() {
      final error = _lastError.value;
      final buildError = _lastBuildError.value;
      if ((error == null || error.isEmpty) && buildError == null) {
        return const SizedBox.shrink();
      }
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.withValues(alpha: 0.35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 18, color: Colors.redAccent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                  error ??
                      'Build failed — ask AI to fix it, or check the Console log.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, height: 1.4)),
            ),
            if (buildError != null && !_generating.value)
              TextButton(
                onPressed: _fixBuildWithAi,
                child: const Text('Ask AI to fix'),
              ),
            if (_lastPrompt.isNotEmpty && !_generating.value)
              TextButton(
                onPressed: () {
                  _promptCtrl.text = _lastPrompt;
                  _generate();
                },
                child: const Text('Retry'),
              ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 16),
              onPressed: () {
                _lastError.value = null;
                _lastBuildError.value = null;
              },
            ),
          ],
        ),
      );
    });
  }

  // ─── Console pane (Gradle output + APK actions) ───────────────────────

  String _errorCategory(CubicAppBuildError e) {
    final f = e.file.toLowerCase();
    final m = e.message.toLowerCase();
    if (m.contains('could not resolve') ||
        m.contains('failed to transform') ||
        m.contains('no cached version') ||
        m.contains('dependenc')) {
      return 'Dependencies';
    }
    if (f.endsWith('.kt') ||
        f.endsWith('.kts') ||
        m.contains('unresolved reference') ||
        m.contains('type mismatch') ||
        m.contains('cannot access')) {
      return 'Kotlin';
    }
    if (m.contains('resource') ||
        (m.contains('not found') &&
            (f.contains('manifest') || f.endsWith('.xml')))) {
      return 'Resources';
    }
    if (m.contains('duplicate class') || m.contains('manifest merger')) {
      return 'Manifest / Dex';
    }
    return 'Build';
  }

  /// Categorized diagnosis of the last failed build: tap a group to
  /// send only those errors to the AI fix loop.
  Widget _buildDiagnosisStrip(BuildContext context) {
    if (_building || _lastBuildErrors.isEmpty) {
      return const SizedBox.shrink();
    }
    final byCat = <String, List<CubicAppBuildError>>{};
    for (final e in _lastBuildErrors) {
      byCat.putIfAbsent(_errorCategory(e), () => []).add(e);
    }
    final cats = byCat.keys.toList()
      ..sort((a, b) => byCat[b]!.length.compareTo(byCat[a]!.length));
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bug_report_rounded,
                  size: 15, color: Colors.red),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Diagnosed ${_lastBuildErrors.length} error(s) — tap a group to fix only those:',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.red.shade800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final cat in cats) ...[
                  ActionChip(
                    avatar: const Icon(Icons.bug_report_rounded,
                        size: 13, color: Colors.red),
                    label: Text('$cat · ${byCat[cat]!.length}'),
                    onPressed: () =>
                        _fixBuildWithAi(onlyErrors: byCat[cat]),
                  ),
                  const SizedBox(width: 6),
                ],
                TextButton(
                  onPressed: () => _fixBuildWithAi(),
                  child: const Text('Fix all with AI'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _consolePane(BuildContext context, bool isDark) {
    final running = _buildStatus == 'building';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  running
                      ? 'Building on this device…'
                      : _buildStatus == 'success'
                          ? 'Last build succeeded'
                          : _buildStatus == 'failed'
                              ? 'Last build failed'
                              : 'No build yet',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: () => Get.to(() => const CubicAppLogcatView()),
                icon: const Icon(LucideIcons.activity, size: 14),
                label: const Text('Logcat'),
              ),
              const SizedBox(width: 4),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Dt.accent),
                onPressed: _building ? null : _buildOnDevice,
                icon: const Icon(LucideIcons.hammer, size: 14),
                label: Text(running ? 'Building…' : 'Build APK'),
              ),
            ],
          ),
        ),
        _buildDiagnosisStrip(context),
        Expanded(
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: SingleChildScrollView(
              child: SelectableText.rich(
                TextSpan(
                  style: GoogleFonts.firaCode(
                      fontSize: 10.5,
                      height: 1.5,
                      color: const Color(0xFFE2E8F0)),
                  children: styledLogSpans(
                    _buildLog.isEmpty
                        ? '> gradle :app:assembleDebug\n\n'
                            'Gradle output appears here. The first build downloads '
                            'AndroidX/AGP and can take several minutes; later builds '
                            'reuse the cache.'
                        : _buildLog,
                    base: const Color(0xFFE2E8F0),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_builtApk != null || _builtAab != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                if (_builtApk != null)
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.install_mobile_rounded, size: 18),
                      label: const Text('Install APK'),
                      onPressed: _installBuiltApk,
                    ),
                  ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Share artifact',
                  icon: const Icon(LucideIcons.share2),
                  onPressed: _builtApk != null ? _shareBuiltApk : _shareBuiltAab,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _shareBuiltAab() async {
    final path = _builtAab;
    if (path == null) return;
    try {
      await Share.shareXFiles([XFile(path)]);
    } catch (e) {
      AppSnackbar.showTop('Share failed', '$e', type: 'error');
    }
  }

  // ─── Preview pane ───────────────────────────────────────────────────

  String _fmtGb(Object? v) {
    final n = (v as num?)?.toDouble() ?? 0;
    return n <= 0 ? '—' : '${(n / 1073741824).toStringAsFixed(1)} GB';
  }

  Future<void> _installAndLaunch() async {
    final apk = _builtApk;
    final pkg = _project.value?.appId ?? '';
    if (apk == null || _building || pkg.isEmpty) return;
    final err = await _apkInstaller.installApkFile(apk);
    if (!mounted) return;
    if (err != null && err.isNotEmpty) {
      AppSnackbar.showTop('Install failed', err, type: 'error');
      return;
    }
    setState(() => _installedFor = apk);
    final ok = await ScreenCaptureService.launchApp(pkg);
    if (!mounted) return;
    setState(() => _launched = ok);
    AppSnackbar.showTop(
      ok ? 'App launched' : 'Installed',
      ok
          ? '$pkg is running on this phone. Capture a screenshot to preview it here.'
          : 'Installed — open it from your home screen.',
      logHistory: false,
    );
  }

  Future<void> _openInstalledApp() async {
    final pkg = _project.value?.appId ?? '';
    if (pkg.isEmpty) return;
    final ok = await ScreenCaptureService.launchApp(pkg);
    if (!mounted) return;
    setState(() => _launched = ok);
    if (!ok) {
      AppSnackbar.showTop('Not installed',
          'Build and install the APK first.', logHistory: false);
    }
  }

  Future<void> _capturePreview() async {
    final pkg = _project.value?.appId ?? '';
    if (pkg.isEmpty || _capturing) return;
    setState(() => _capturing = true);
    final path = await ScreenCaptureService.captureApp(pkg);
    if (!mounted) return;
    setState(() {
      _capturing = false;
      if (path != null) {
        _previewShotPath = path;
        _launched = true;
      }
    });
    AppSnackbar.showTop(
      path != null ? 'Preview captured' : 'Capture failed',
      path != null
          ? 'Screenshot from this phone is in the frame below.'
          : 'Permission denied or capture timed out.',
      type: path == null ? 'error' : 'success',
      logHistory: false,
    );
  }

  Widget _previewStep(IconData icon, String label, bool done, bool isDark) {
    final color = done
        ? const Color(0xFF10B981)
        : Theme.of(context).hintColor.withValues(alpha: 0.55);
    return Expanded(
      child: Column(children: [
        Icon(done ? Icons.check_circle_rounded : icon, size: 20, color: color),
        const SizedBox(height: 4),
        Text(label,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 11, fontWeight: FontWeight.w700, color: color)),
      ]),
    );
  }

  /// On-device preview: this phone's specs + build/install/launch
  /// steps + a phone frame holding the latest screen capture.
  Widget _devicePreviewCard(BuildContext context, bool isDark) {
    final built = _builtApk != null || _builtAab != null;
    final installed = _builtApk != null && _installedFor == _builtApk;
    final shot = _previewShotPath;
    final hasShot = shot != null && File(shot).existsSync();
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.black.withValues(alpha: 0.04)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(LucideIcons.smartphone, size: 16, color: Dt.accent),
            const SizedBox(width: 8),
            Text('On-device preview',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 14, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 8),
          FutureBuilder<Map<String, dynamic>>(
            future: ScreenCaptureService.deviceInfo(),
            builder: (context, snap) {
              final info = snap.data ?? const {};
              TextStyle s(bool strong) => GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
                    color: strong
                        ? Theme.of(context).colorScheme.onSurface
                        : Theme.of(context).hintColor,
                  );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [
                      if ((info['model'] as String?)?.isNotEmpty == true)
                        info['model'],
                      if ((info['androidVersion'] as String?)
                              ?.isNotEmpty ==
                          true)
                        info['androidVersion'],
                    ].join(' · '),
                    style: s(true),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'RAM ${_fmtGb(info['availRamBytes'])} free of ${_fmtGb(info['totalRamBytes'])} · Storage ${_fmtGb(info['freeStorageBytes'])} free of ${_fmtGb(info['totalStorageBytes'])}',
                    style: s(false),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Row(children: [
            _previewStep(Icons.build_rounded, 'Build', built, isDark),
            _previewStep(
                Icons.download_rounded, 'Install', installed, isDark),
            _previewStep(
                Icons.play_arrow_rounded, 'Launch', _launched, isDark),
          ]),
          const SizedBox(height: 14),
          Center(
            child: Container(
              width: 190,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.25)
                        : Colors.black.withValues(alpha: 0.3),
                    width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: AspectRatio(
                  aspectRatio: 9 / 17.5,
                  child: hasShot
                      ? Image.file(File(shot), fit: BoxFit.cover)
                      : Container(
                          color: isDark
                              ? const Color(0xFF23232E)
                              : const Color(0xFFF1F5F9),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(LucideIcons.smartphone,
                                  size: 34,
                                  color: Theme.of(context)
                                      .hintColor
                                      .withValues(alpha: 0.5)),
                              const SizedBox(height: 10),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: Text(
                                  installed
                                      ? 'Launched app will appear here.\nTap Capture screenshot.'
                                      : 'Build & install the APK,\nthen capture a screenshot.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      color: Theme.of(context).hintColor),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ),
          if (_capturing) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(minHeight: 2),
            const SizedBox(height: 6),
            Text('Capturing from this phone…',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11, color: Theme.of(context).hintColor)),
          ],
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
              onPressed: (_builtApk != null && !_building)
                  ? _installAndLaunch
                  : null,
              icon: const Icon(LucideIcons.download, size: 15),
              label: const Text('Install & launch'),
            ),
            OutlinedButton.icon(
              onPressed: (installed && !_capturing) ? _capturePreview : null,
              icon: const Icon(LucideIcons.camera, size: 15),
              label: Text(_capturing ? 'Capturing…' : 'Capture screenshot'),
            ),
            OutlinedButton.icon(
              onPressed: installed ? _openInstalledApp : null,
              icon: const Icon(LucideIcons.play, size: 15),
              label: const Text('Open app'),
            ),
          ]),
          if (installed && !_capturing && !hasShot)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                "When Android asks to record the screen, choose "
                "\"Entire screen\" so the launched app is captured.",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5, color: Theme.of(context).hintColor),
              ),
            ),
        ],
      ),
    );
  }

  Widget _previewPane(BuildContext context, bool isDark) {
    if (_generatedFiles.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.smartphone,
                  size: 48,
                  color: Theme.of(context).hintColor.withValues(alpha: 0.3)),
              const SizedBox(height: 16),
              Text(
                'No project yet',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).hintColor),
              ),
              const SizedBox(height: 8),
              Text(
                'Pick a starter template, or describe your app below and AI will generate the Android project.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    height: 1.45,
                    color: Theme.of(context).hintColor),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _backToGallery,
                icon: const Icon(LucideIcons.layoutGrid, size: 15),
                label: const Text('Browse starter templates'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _appIdentityCard(context, isDark),
        const SizedBox(height: 16),
        _devicePreviewCard(context, isDark),
        const SizedBox(height: 16),
        if (_builtApk != null || _builtAab != null) ...[
          _artifactReadyCard(context, isDark),
          const SizedBox(height: 16),
        ],
        // Live preview for HTML/JS/CSS content (WebView wrapper apps)
        if (_hasWebPreview()) _livePreviewSection(context, isDark),
        if (_hasWebPreview()) const SizedBox(height: 16),
        _infoCard(context, isDark),
        const SizedBox(height: 16),
        _projectSummary(context, isDark),
      ],
    );
  }

  /// The "home" card of a project: identity + the two primary actions, so the
  /// main job (build an APK) is always one tap away.
  Widget _appIdentityCard(BuildContext context, bool isDark) {
    final p = _project.value;
    final t = _selectedTemplate.value;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Dt.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_iconForTemplate(t?.icon ?? 'file'),
                    size: 20, color: Dt.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p?.name ?? 'Android project',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 15, fontWeight: FontWeight.w800)),
                    Text(p?.appId ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.firaCode(
                            fontSize: 10.5,
                            color: Theme.of(context).hintColor)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${t?.name ?? 'Custom'} · ${_generatedFiles.length} files · Android (Kotlin, API 34)',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5, color: Theme.of(context).hintColor),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Dt.accent),
                  onPressed: _building ? null : _buildOnDevice,
                  icon: const Icon(LucideIcons.hammer, size: 16),
                  label: Text(_building ? 'Building…' : 'Build APK on device'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Export ZIP',
                icon: const Icon(LucideIcons.download, size: 18),
                onPressed: _exportZip,
              ),
              IconButton(
                tooltip: 'Build console',
                icon: const Icon(LucideIcons.terminal, size: 18),
                onPressed: () => _tab.value = 'console',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _artifactReadyCard(BuildContext context, bool isDark) {
    final isApk = _builtApk != null;
    final path = _builtApk ?? _builtAab ?? '';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.check_circle_rounded,
                size: 18, color: Colors.green),
            const SizedBox(width: 8),
            Expanded(
              child: Text(isApk ? 'APK built on this device' : 'AAB built',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13, fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(path,
              style: GoogleFonts.firaCode(
                  fontSize: 10, color: Theme.of(context).hintColor)),
          const SizedBox(height: 10),
          Row(children: [
            if (isApk)
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.install_mobile_rounded, size: 16),
                  label: const Text('Install on this device'),
                  onPressed: _installBuiltApk,
                ),
              )
            else
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(LucideIcons.share2, size: 16),
                  label: const Text('Share AAB'),
                  onPressed: _shareBuiltAab,
                ),
              ),
            if (isApk) ...[
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Share APK',
                icon: const Icon(LucideIcons.share2),
                onPressed: _shareBuiltApk,
              ),
            ],
          ]),
        ],
      ),
    );
  }

  Widget _infoCard(BuildContext context, bool isDark) {
    final t = _selectedTemplate.value;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Dt.accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Dt.accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_iconForTemplate(t?.icon ?? 'file'),
                  size: 18, color: Dt.accent),
              const SizedBox(width: 8),
              Text(t?.name ?? 'Project',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 14, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Build the APK right here (Gradle runs on-device), or push the exported ZIP to GitHub — the included Actions workflow builds it there too.',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12, height: 1.45, color: Theme.of(context).hintColor),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _stepBadge('1', 'Build APK'),
              const SizedBox(width: 8),
              Icon(LucideIcons.arrowRight, size: 12, color: Theme.of(context).hintColor),
              const SizedBox(width: 8),
              _stepBadge('2', 'Install'),
              const SizedBox(width: 8),
              Icon(LucideIcons.arrowRight, size: 12, color: Theme.of(context).hintColor),
              const SizedBox(width: 8),
              _stepBadge('3', 'Test app'),
            ],
          ),
          const SizedBox(height: 12),
          // APK install is inherently Android (PackageInstaller). On
          // desktop the OS can't install APKs — hide instead of failing.
          if (Platform.isAndroid)
            OutlinedButton.icon(
              icon: const Icon(LucideIcons.packageOpen, size: 14),
              label: const Text('Install APK from device'),
              onPressed: _installApk,
            ),
        ],
      ),
    );
  }

  /// Pick a downloaded APK (SAF) and install it without ADB.
  Future<void> _installApk() async {
    if (!Get.isRegistered<ApkInstallerService>()) {
      AppSnackbar.showTop('Unavailable', 'Installer service is not running.');
      return;
    }
    final err =
        await Get.find<ApkInstallerService>().pickAndInstall();
    if (err == null) {
      AppSnackbar.showTop('Installing', 'Confirm the install on your device.');
    } else if (err != 'No file picked.') {
      AppSnackbar.showTop('Install failed', err);
    }
  }

  Widget _stepBadge(String num, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: const BoxDecoration(
            color: Dt.accent,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(num,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white)),
          ),
        ),
        const SizedBox(width: 4),
        Text(label,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 10, fontWeight: FontWeight.w600)),
      ],
    );
  }

  bool _hasWebPreview() {
    if (_generatedFiles.isEmpty) return false;
    // Check if any generated file is HTML/JS/CSS (previewable content)
    return _generatedFiles.keys.any((f) =>
        f.endsWith('.html') ||
        f.endsWith('.js') ||
        f.endsWith('.css') ||
        f.endsWith('.htm'));
  }

  Widget _livePreviewSection(BuildContext context, bool isDark) {
    return Container(
      height: 300,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : Dt.hairline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: LivePreview(
        htmlContent: _composePreviewHtml(),
        title: 'Live Preview',
      ),
    );
  }

  String _composePreviewHtml() {
    // If there's an index.html, use it; otherwise compose from all files
    final indexHtml = _generatedFiles['index.html'] ?? _generatedFiles['assets/index.html'];
    if (indexHtml != null) {
      // Inline CSS/JS into HTML
      var html = indexHtml;
      final cssFiles = _generatedFiles.entries.where((e) => e.key.endsWith('.css'));
      final jsFiles = _generatedFiles.entries.where((e) => e.key.endsWith('.js'));
      for (final css in cssFiles) {
        html = html.replaceAll(
          RegExp(r'<link\s+rel="stylesheet"\s+href="[^"]*${css.key}"\s*/?>'),
          '<style>${css.value}</style>',
        );
      }
      for (final js in jsFiles) {
        html = html.replaceAll(
          RegExp(r'<script\s+src="[^"]*${js.key}"\s*></script>'),
          '<script>${js.value}</script>',
        );
      }
      return html;
    }
    // Fallback: compose from all files
    final buffer = StringBuffer('<!DOCTYPE html><html><head><meta charset="utf-8"></head><body>');
    for (final entry in _generatedFiles.entries) {
      if (entry.key.endsWith('.css')) {
        buffer.write('<style>${entry.value}</style>');
      } else if (entry.key.endsWith('.js')) {
        buffer.write('<script>${entry.value}</script>');
      } else if (entry.key.endsWith('.html') || entry.key.endsWith('.htm')) {
        buffer.write(entry.value);
      }
    }
    buffer.write('</body></html>');
    return buffer.toString();
  }

  Widget _projectSummary(BuildContext context, bool isDark) {
    final files = _generatedFiles.keys.toList()..sort();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.folderOpen, size: 16, color: Dt.accent),
              const SizedBox(width: 8),
              Text('${files.length} files',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13, fontWeight: FontWeight.w800)),
              const Spacer(),
              TextButton.icon(
                onPressed: _exportZip,
                icon: const Icon(LucideIcons.download, size: 14),
                label: const Text('Export ZIP'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...files.map((f) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Icon(_iconForFile(f),
                        size: 12,
                        color: Dt.accent.withValues(alpha: 0.7)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(f,
                          style: GoogleFonts.firaCode(
                              fontSize: 10.5, color: Theme.of(context).hintColor)),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  // ─── Files pane ─────────────────────────────────────────────────────

  Future<Directory> _projectStorageDir() async {
    final base = await AppStorage.cubicAppProjects();
    return Directory(
        '${base.path}${Platform.pathSeparator}${_project.value?.id ?? 'project'}.json');
  }

  Widget _filesPane(BuildContext context, bool isDark) {
    if (_generatedFiles.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Pick a template or describe an app — its Kotlin/XML files will land here.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13, height: 1.5, color: Theme.of(context).hintColor)),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _backToGallery,
              icon: const Icon(LucideIcons.layoutGrid, size: 15),
              label: const Text('Browse starter templates'),
            ),
          ]),
        ),
      );
    }

    final paths = _generatedFiles.keys.toList()..sort();
    final root = buildCubicAppFileTree(paths);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        // Where the project lives on device (unified CubicLM root).
        FutureBuilder<Directory>(
          future: _projectStorageDir(),
          builder: (context, snap) {
            final path = snap.data?.path;
            if (path == null || path.isEmpty) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: path));
                  AppSnackbar.showTop('Copied path', path,
                      logHistory: false);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Dt.accent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border:
                        Border.all(color: Dt.accent.withValues(alpha: 0.25)),
                  ),
                  child: Row(children: [
                    const Icon(LucideIcons.folderOpen,
                        size: 15, color: Dt.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Stored on this device',
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Dt.accent)),
                          Text(path,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.firaCode(
                                  fontSize: 10,
                                  color: Theme.of(context).hintColor)),
                        ],
                      ),
                    ),
                    const Icon(LucideIcons.copy,
                        size: 13, color: Dt.accent),
                  ]),
                ),
              ),
            );
          },
        ),
        Row(children: [
          Text('${paths.length} files',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).hintColor)),
          const Spacer(),
          IconButton(
            tooltip: 'Check Gradle dependency updates',
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.refreshCw,
                size: 16, color: Dt.accent),
            onPressed: () => Get.to(() => CubicAppDependencyUpdatesView(
                  files: _generatedFiles,
                  onFileUpdated: (path, content) {
                    _generatedFiles[path] = content;
                    _persist();
                    setState(() {});
                  },
                )),
          ),
        ]),
        const SizedBox(height: 8),
        ..._renderTree(context, isDark, root.children, 0, ''),
        if (_openFile != null) ...[
          const SizedBox(height: 16),
          _fileViewer(context, isDark, _openFile!),
        ],
      ],
    );
  }

  List<Widget> _renderTree(BuildContext context, bool isDark,
      List<CubicAppFileNode> nodes, int depth, String prefix) {
    final items = <Widget>[];
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      final isLast = i == nodes.length - 1;
      final isExpanded = _expandedFolders.contains(node.path);
      final connector = depth == 0 ? '' : (isLast ? '└── ' : '├── ');

      items.add(
        InkWell(
          onTap: () {
            if (node.isDir) {
              if (isExpanded) {
                _expandedFolders.remove(node.path);
              } else {
                _expandedFolders.add(node.path);
              }
              setState(() {});
            } else {
              setState(() {
                _openFile = node.path;
                _editingFile = false;
                _editCtrl?.dispose();
                _editCtrl = null;
              });
            }
          },
          child: Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Container(
              height: 36,
              decoration: BoxDecoration(
                color: node.path == _openFile
                    ? Dt.accent.withValues(alpha: 0.08)
                    : Colors.transparent,
              ),
              child: Row(
                children: [
                  if (connector.isNotEmpty)
                    Text('$prefix$connector',
                        style: GoogleFonts.firaCode(
                            fontSize: 11,
                            color: Theme.of(context)
                                .hintColor
                                .withValues(alpha: 0.55))),
                  const SizedBox(width: 8),
                  Icon(
                    node.isDir
                        ? (isExpanded
                            ? LucideIcons.chevronDown
                            : LucideIcons.chevronRight)
                        : _iconForFile(node.path),
                    size: node.isDir ? 14 : 14,
                    color: node.isDir
                        ? Theme.of(context).hintColor
                        : Dt.accent,
                  ),
                  if (node.isDir) ...[
                    const SizedBox(width: 4),
                    const Icon(LucideIcons.folder,
                        size: 14, color: Color(0xFFF59E0B)),
                  ],
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      node.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight:
                            node.isDir ? FontWeight.w600 : FontWeight.w400,
                        color: node.path == _openFile
                            ? Dt.accent
                            : (isDark
                                ? AppColors.textPrimary
                                : Dt.textPrimary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      if (node.isDir && isExpanded) {
        final childPrefix =
            depth == 0 ? '' : '$prefix${isLast ? '    ' : '│   '}';
        items.addAll(_renderTree(
            context, isDark, node.children, depth + 1, childPrefix));
      }
    }
    return items;
  }

  /// Other project files that reference [path] by class/layout name
  /// (manifest ↔ MainActivity, Kotlin ↔ R.layout.*), capped at 8.
  List<String> _connectedTo(String path) {
    final files = _generatedFiles;
    if (files.isEmpty) return const [];
    final base = path.split('/').last;
    final stem =
        base.contains('.') ? base.substring(0, base.lastIndexOf('.')) : base;
    if (stem.length <= 2) return const [];
    final out = <String>[];
    for (final e in files.entries) {
      if (e.key == path) continue;
      if (e.value.contains(stem)) out.add(e.key);
    }
    out.sort();
    return out.take(8).toList();
  }

  Widget _fileViewer(BuildContext context, bool isDark, String path) {
    final content = _generatedFiles[path] ?? '';
    return Container(
      constraints: const BoxConstraints(maxHeight: 400),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                Icon(_iconForFile(path), size: 12, color: Dt.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(path.split('/').last,
                      style: GoogleFonts.firaCode(
                          fontSize: 11, color: Colors.white70)),
                ),
                IconButton(
                  tooltip: _viewerWrap ? 'Word wrap on' : 'Word wrap off',
                  icon: const Icon(LucideIcons.wrapText, size: 13),
                  color: _viewerWrap ? Dt.accent : Colors.white54,
                  onPressed: () => setState(() => _viewerWrap = !_viewerWrap),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.copy, size: 12),
                  color: Colors.white54,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: content));
                    AppSnackbar.showTop('Copied', 'File content copied.');
                  },
                ),
                IconButton(
                  tooltip: _editingFile ? 'Save changes' : 'Edit file',
                  icon: Icon(
                      _editingFile ? LucideIcons.check : LucideIcons.pencil,
                      size: 12),
                  color: Colors.white54,
                  onPressed: () {
                    if (_editingFile) {
                      final edited = _editCtrl?.text;
                      if (edited != null && edited != content) {
                        _generatedFiles[path] = edited;
                        _persist();
                        AppSnackbar.showTop('Saved', '$path updated.');
                      }
                      setState(() {
                        _editingFile = false;
                        _editCtrl?.dispose();
                        _editCtrl = null;
                      });
                    } else {
                      setState(() {
                        _editingFile = true;
                        _editCtrl = SyntaxHighlightingController(
                            text: content, path: path, isDark: true);
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          if (!_editingFile && _connectedTo(path).isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  Text('Connected ',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white54)),
                  for (final cp in _connectedTo(path))
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => setState(() {
                          _openFile = cp;
                          _editingFile = false;
                          _editCtrl?.dispose();
                          _editCtrl = null;
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Dt.accent.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(cp.split('/').last,
                              style: GoogleFonts.firaCode(
                                  fontSize: 10, color: Colors.white70)),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          Expanded(
            child: _editingFile
                ? TextField(
                    controller: _editCtrl,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    style: GoogleFonts.firaCode(
                        fontSize: 11, color: Colors.white70, height: 1.5),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.all(12),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: _viewerWrap
                        ? SelectableText.rich(
                            buildHighlightedSpan(
                                highlight(content, path, isDark: true),
                                fontSize: 11),
                          )
                        : SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SelectableText.rich(
                              buildHighlightedSpan(
                                  highlight(content, path, isDark: true),
                                  fontSize: 11),
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  // ─── Chat pane & Improvements ─────────────────────────────────────

  static const _chatSuggestions = [
    '✨ Add Dark Mode theme',
    '🚀 Add Floating Action Button',
    '🗄️ Setup Room Database',
    '🌐 Add Retrofit API Client',
    '📱 Create Settings Screen',
    '🔒 Integrate Firebase Auth',
    '🎨 Redesign with Material 3',
    '📊 Add Live Data Chart',
  ];

  /// Contextual chips (CubicWeb parity): errors and missing
  /// capabilities first, then the static starter ideas.
  List<String> get _suggestions {
    final out = <String>[];
    final files = _generatedFiles;
    bool hasPath(String n) =>
        files.keys.any((k) => k.toLowerCase().contains(n));
    bool hasContent(String n) =>
        files.values.any((c) => c.toLowerCase().contains(n));
    if (_lastError.value != null) out.add('Fix the generation error');
    if (_lastBuildError.value != null) out.add('Fix the build error');
    if (!hasPath('room') && !hasContent('roomdatabase')) {
      out.add('🗄️ Setup Room Database');
    }
    if (!hasContent('retrofit')) out.add('🌐 Add Retrofit API Client');
    if (!hasContent('issystemindarktheme') && !hasContent('darktheme')) {
      out.add('✨ Add Dark Mode theme');
    }
    if (!hasPath('/nav') && !hasContent('navhost')) {
      out.add('🧭 Add Navigation');
    }
    for (var i = _chatMsgs.length - 1; i >= 0; i--) {
      if (_chatMsgs[i].role == 'user') {
        if (_chatMsgs[i].text.toLowerCase().contains('dark')) {
          out.add('Refine dark mode contrast and colors');
        }
        break;
      }
    }
    for (final s in _chatSuggestions) {
      if (!out.contains(s)) out.add(s);
    }
    return out.take(6).toList();
  }

  void _applySuggestion(String suggestion) {
    final cleanText = suggestion.replaceAll(RegExp(r'^[^\w\s]+\s*'), '');
    _promptCtrl.text = cleanText;
    _generate();
  }

  Future<void> _pickAttachment() async {
    try {
      final result = await FilePicker.pickFiles(allowMultiple: true);
      if (result != null && result.files.isNotEmpty) {
        for (final f in result.files) {
          if (f.name.isNotEmpty && !_attachedFiles.contains(f.name)) {
            _attachedFiles.add(f.name);
          }
        }
        AppSnackbar.showTop(
            'Attached', '${result.files.length} file(s) attached',
            type: 'info');
      }
    } catch (e) {
      AppSnackbar.showTop('Attachment failed', e.toString(), type: 'error');
    }
  }

  Widget _chatPane(BuildContext context, bool isDark) {
    return Obx(() {
      if (_chatMsgs.isEmpty) {
        return _emptyChatPane(context, isDark);
      }
      final streaming = _streamingText.value;
      final showStream = _generating.value && streaming.isNotEmpty;
      return ListView.builder(
        controller: _chatScroll,
        padding: const EdgeInsets.all(16),
        itemCount: _chatMsgs.length + (showStream ? 1 : 0) + (_generating.value && !showStream ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == _chatMsgs.length) {
            if (showStream) {
              return _chatBubble(context, isDark, _ChatMsg(role: 'assistant', text: streaming));
            }
            return _typingIndicator(isDark);
          }
          if (i == _chatMsgs.length + 1 && showStream) {
            return _typingIndicator(isDark);
          }
          final msg = _chatMsgs[i];
          return _chatBubble(context, isDark, msg);
        },
      );
    });
  }

  Widget _emptyChatPane(BuildContext context, bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 24),
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Dt.accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(LucideIcons.sparkles, size: 26, color: Dt.accent),
          ),
          const SizedBox(height: 16),
          Text(
            'CubicApp AI Builder',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.textPrimary : Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Describe changes and AI will update the Android project files.\nYour current files are kept unless replaced.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              height: 1.5,
              color: Theme.of(context).hintColor,
            ),
          ),
          const SizedBox(height: 28),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Quick Prompts:',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).hintColor,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _suggestions.map((s) {
              return InkWell(
                onTap: () => _applySuggestion(s),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : Colors.grey.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.1)
                          : Dt.hairline,
                    ),
                  ),
                  child: Text(
                    s,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: isDark ? AppColors.textPrimary : Colors.black87,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _chatBubble(BuildContext context, bool isDark, _ChatMsg msg) {
    final isUser = msg.role == 'user';
    final timeStr =
        '${msg.timestamp.hour.toString().padLeft(2, '0')}:${msg.timestamp.minute.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 32,
              height: 32,
              margin: const EdgeInsets.only(right: 8, top: 2),
              decoration: BoxDecoration(
                color: isDark
                    ? Dt.accent.withValues(alpha: 0.2)
                    : Dt.accent.withValues(alpha: 0.1),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Dt.accent.withValues(alpha: 0.3),
                ),
              ),
              child: const Icon(LucideIcons.sparkles, size: 16, color: Dt.accent),
            ),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.82,
              ),
              decoration: BoxDecoration(
                color: isUser
                    ? Dt.accent
                    : (isDark ? AppColors.surface : Colors.white),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isUser ? 16 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 16),
                ),
                border: isUser
                    ? null
                    : Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Dt.hairline),
                boxShadow: !isUser
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        )
                      ]
                    : null,
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Content
                    if (isUser)
                      SelectableText(
                        msg.text,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          height: 1.5,
                          color: Colors.white,
                        ),
                      )
                    else
                      MarkdownBody(
                        data: msg.text,
                        selectable: true,
                        styleSheet: MarkdownStyleSheet(
                          p: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            height: 1.5,
                            color: isDark ? AppColors.textPrimary : Colors.black87,
                          ),
                          code: GoogleFonts.firaCode(
                            fontSize: 12,
                            backgroundColor: isDark
                                ? Colors.black26
                                : Colors.black.withValues(alpha: 0.05),
                          ),
                          codeblockDecoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E1E2E)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.1)
                                  : Colors.black.withValues(alpha: 0.08),
                            ),
                          ),
                          codeblockPadding: const EdgeInsets.all(12),
                        ),
                      ),

                    // File Changes Card (if updatedFiles present)
                    if (!isUser &&
                        msg.updatedFiles != null &&
                        msg.updatedFiles!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _fileChangesCard(context, isDark, msg.updatedFiles!),
                    ],

                    const SizedBox(height: 8),

                    // Bubble footer: Time + Copy + Regenerate/Edit
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          timeStr,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            color: isUser
                                ? Colors.white.withValues(alpha: 0.7)
                                : Theme.of(context).hintColor,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: () {
                                Clipboard.setData(
                                    ClipboardData(text: msg.text));
                                AppSnackbar.showTop('Copied',
                                    'Message copied to clipboard',
                                    type: 'info');
                              },
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: Icon(
                                  LucideIcons.copy,
                                  size: 13,
                                  color: isUser
                                      ? Colors.white70
                                      : Theme.of(context).hintColor,
                                ),
                              ),
                            ),
                            if (isUser) ...[
                              const SizedBox(width: 6),
                              InkWell(
                                onTap: () {
                                  _promptCtrl.text = msg.text;
                                },
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 4),
                                  child: Icon(
                                    LucideIcons.edit3,
                                    size: 13,
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                            ] else if (_lastPrompt.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              InkWell(
                                onTap: () {
                                  _promptCtrl.text = _lastPrompt;
                                  _generate();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4),
                                  child: Icon(
                                    LucideIcons.rotateCcw,
                                    size: 13,
                                    color: Theme.of(context).hintColor,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (isUser) ...[
            Container(
              width: 32,
              height: 32,
              margin: const EdgeInsets.only(left: 8, top: 2),
              decoration: const BoxDecoration(
                color: Dt.accent,
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.user, size: 16, color: Colors.white),
            ),
          ],
        ],
      ),
    );
  }

  Widget _fileChangesCard(
      BuildContext context, bool isDark, List<String> files) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withValues(alpha: 0.3)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Dt.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.checkCircle2, size: 14, color: Colors.greenAccent),
              const SizedBox(width: 6),
              Text(
                'Modified Files (${files.length})',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.textPrimary : Colors.black87,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...files.take(4).map((f) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Icon(_iconForFile(f), size: 12, color: Dt.accent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        f,
                        style: GoogleFonts.firaCode(
                          fontSize: 11,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        _openFile = f;
                        _tab.value = 'files';
                      },
                      child: Text(
                        'View',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Dt.accent,
                        ),
                      ),
                    ),
                  ],
                ),
              )),
          if (files.length > 4)
            Text(
              '+ ${files.length - 4} more files',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: Theme.of(context).hintColor,
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              _chatActionButton(context, isDark, LucideIcons.eye, 'Preview', () {
                _tab.value = 'preview';
              }),
              const SizedBox(width: 8),
              _chatActionButton(context, isDark, LucideIcons.folderOpen, 'Files', () {
                _tab.value = 'files';
              }),
              const SizedBox(width: 8),
              _chatActionButton(context, isDark, LucideIcons.hammer, 'Build APK', () {
                _showBuildSheet();
              }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chatActionButton(
      BuildContext context, bool isDark, IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Dt.accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: Dt.accent),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Dt.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _typingIndicator(bool isDark) {

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14, left: 40),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surface : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Dt.hairline),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            )
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Dt.accent.withValues(alpha: 0.8)),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Obx(() {
                final chars = _streamChars.value;
                final secs = _genStartTime != null
                    ? DateTime.now()
                            .difference(_genStartTime!)
                            .inMilliseconds /
                        1000.0
                    : 0.0;
                final spd =
                    secs > 0.5 ? (chars / secs).toStringAsFixed(0) : '0';
                return Text(
                  _paused.value
                      ? 'Paused…'
                      : chars > 0
                          ? 'Writing code… ${(chars / 1000).toStringAsFixed(1)}k chars · $spd c/s · ${secs.toStringAsFixed(0)}s'
                          : 'Thinking…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: Theme.of(context).hintColor,
                      fontWeight: FontWeight.w500),
                );
              }),
            ),
            const SizedBox(width: 12),
            Obx(() => InkWell(
                  onTap: () => _paused.value = !_paused.value,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Dt.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      children: [
                        Icon(
                            _paused.value
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            size: 12,
                            color: Dt.accent),
                        const SizedBox(width: 4),
                        Text(
                          _paused.value ? 'Resume' : 'Pause',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Dt.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
            const SizedBox(width: 8),
            InkWell(
              onTap: _stopGeneration,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.stop_rounded, size: 12, color: Colors.redAccent),
                    const SizedBox(width: 4),
                    Text(
                      'Stop',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.redAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Input bar ──────────────────────────────────────────────────────

  Widget _inputBar(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        border: Border(
          top: BorderSide(
              color: isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Suggestion chips row above input box when in Chat tab
            Obx(() {
              if (_tab.value != 'chat' || _chatMsgs.isEmpty) {
                return const SizedBox.shrink();
              }
              return Container(
                height: 32,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _suggestions.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (context, index) {
                    final s = _suggestions[index];
                    return InkWell(
                      onTap: () => _applySuggestion(s),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : Colors.grey.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Dt.hairline,
                          ),
                        ),
                        child: Text(
                          s,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            }),

            // Queued prompts (sent while generating).
            Obx(() {
              if (_queue.isEmpty) return const SizedBox.shrink();
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                child: Row(children: [
                  const Icon(Icons.queue_rounded,
                      size: 14, color: Dt.accent),
                  const SizedBox(width: 6),
                  Text('${_queue.length} queued — will run next',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Dt.accent)),
                  const Spacer(),
                  InkWell(
                    onTap: () => _queue.clear(),
                    child: Icon(LucideIcons.x,
                        size: 14, color: Theme.of(context).hintColor),
                  ),
                ]),
              );
            }),

            // Attached files badges
            Obx(() {
              if (_attachedFiles.isEmpty) return const SizedBox.shrink();
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _attachedFiles.map((f) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Dt.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Dt.accent.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.paperclip,
                              size: 11, color: Dt.accent),
                          const SizedBox(width: 4),
                          Text(
                            f,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Dt.accent,
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: () => _attachedFiles.remove(f),
                            child: const Icon(LucideIcons.x,
                                size: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              );
            }),

            // Composer card — mirrors CubicWeb Builder's ask bar: text on
            // top, then attach + model pill + context chip + CTA below.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? AppColors.surface : Dt.card,
                borderRadius: BorderRadius.circular(Dt.rComposer),
                border: isDark
                    ? Border.all(color: Colors.white.withValues(alpha: 0.08))
                    : null,
                boxShadow: [
                  BoxShadow(
                    color:
                        Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
                    child: TextField(
                      controller: _promptCtrl,
                      minLines: 1,
                      maxLines: 6,
                      textInputAction: TextInputAction.newline,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                        color:
                            isDark ? AppColors.textPrimary : Dt.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: _project.value == null
                            ? 'Describe what to build…'
                            : 'Ask AI to change anything…',
                        hintStyle: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Dt.textPlaceholder,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        fillColor: Colors.transparent,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 10),
                      ),
                      onSubmitted: (_) => _generate(),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      AppCircleButton(
                        icon: LucideIcons.plus,
                        tooltip: 'Add attachment or tools',
                        onTap: () => showAddToChatSheet(
                          context,
                          isDark: isDark,
                          onCamera: () {},
                          onImage: () {},
                          onFile: _pickAttachment,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Model switcher — same pill as CubicWeb Builder/chat.
                      Flexible(
                        child: Obx(() => AppModelPill(
                              label: _modelLabel(),
                              onTap: () => showModelSwitcherSheet(context),
                            )),
                      ),
                      const SizedBox(width: 6),
                      // Context chip: current starter + file count.
                      Obx(() {
                        final t = _selectedTemplate.value;
                        final label = t == null
                            ? 'Android · Kotlin'
                            : '${t.name} · ${_generatedFiles.length} files';
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 7),
                          decoration: BoxDecoration(
                            color: Dt.accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: Dt.accent.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            label,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Dt.accent),
                          ),
                        );
                      }),
                      const Spacer(),
                      AppCircleButton(
                        icon: _isListening ? LucideIcons.mic : LucideIcons.micOff,
                        tooltip: _isListening ? 'Listening…' : 'Voice input',
                        iconColor: _isListening ? AppColors.error : null,
                        onTap: _toggleVoice,
                      ),
                      const SizedBox(width: 6),
                      Obx(() {
                        final busy = _generating.value;
                        final hasContent =
                            _promptCtrl.text.trim().isNotEmpty;
                        // Busy + typed text = queue (CubicWeb parity);
                        // busy + empty = Stop.
                        final queueing = busy && hasContent;
                        return Tooltip(
                          message: queueing
                              ? 'Queue — runs after current generation'
                              : busy
                                  ? 'Stop'
                                  : (hasContent
                                      ? 'Generate'
                                      : 'Describe your app first'),
                          child: AppCtaButton(
                            icon: queueing
                                ? Icons.queue_rounded
                                : busy
                                    ? LucideIcons.square
                                    : LucideIcons.arrowUp,
                            onTap: queueing
                                ? _generate
                                : busy
                                    ? _stopGeneration
                                    : (hasContent ? _generate : null),
                          ),
                        );
                      }),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Helpers ────────────────────────────────────────────────────────

  IconData _iconForTemplate(String name) {
    switch (name) {
      case 'globe':
        return LucideIcons.globe;
      case 'watch':
        return LucideIcons.watch;
      case 'layout':
        return LucideIcons.layoutTemplate;
      case 'smartphone':
        return LucideIcons.smartphone;
      case 'file':
        return LucideIcons.file;
      case 'stickyNote':
        return LucideIcons.stickyNote;
      case 'checkSquare':
        return LucideIcons.checkSquare;
      case 'calculator':
        return LucideIcons.calculator;
      case 'brainCircuit':
        return LucideIcons.brainCircuit;
      case 'sparkles':
        return LucideIcons.sparkles;
      default:
        return LucideIcons.fileCode2;
    }
  }

  IconData _iconForFile(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.kt')) return LucideIcons.fileCode2;
    if (p.endsWith('.xml')) return LucideIcons.fileCode2;
    if (p.endsWith('.gradle') || p.endsWith('.gradle.kts')) {
      return LucideIcons.settings;
    }
    if (p.endsWith('.json')) return LucideIcons.braces;
    if (p.endsWith('.md')) return LucideIcons.fileText;
    if (p.endsWith('.yml') || p.endsWith('.yaml')) return LucideIcons.fileCode2;
    if (p.endsWith('.gitignore')) return LucideIcons.gitBranch;
    return LucideIcons.file;
  }
}

// ─── Internal models ──────────────────────────────────────────────────────

class _ChatMsg {
  final String role; // user | assistant
  final String text;
  final DateTime timestamp;
  final List<String>? updatedFiles;

  _ChatMsg({
    required this.role,
    required this.text,
    DateTime? timestamp,
    this.updatedFiles,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'r': role,
        't': text,
        'ts': timestamp.millisecondsSinceEpoch,
        if (updatedFiles != null) 'f': updatedFiles,
      };

  factory _ChatMsg.fromMap(Map<dynamic, dynamic> m) => _ChatMsg(
        role: m['r']?.toString() ?? 'assistant',
        text: m['t']?.toString() ?? '',
        timestamp: DateTime.fromMillisecondsSinceEpoch(
            (m['ts'] as num?)?.toInt() ??
                DateTime.now().millisecondsSinceEpoch),
        updatedFiles:
            (m['f'] as List?)?.map((e) => e.toString()).toList(),
      );
}



