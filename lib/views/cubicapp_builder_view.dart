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

part 'cubicapp/cubicapp_build_part.dart';
part 'cubicapp/cubicapp_chat_engine.dart';
part 'cubicapp/cubicapp_chat_input.dart';
part 'cubicapp/cubicapp_chat_widgets.dart';
part 'cubicapp/cubicapp_files_part.dart';
part 'cubicapp/cubicapp_home_part.dart';
part 'cubicapp/cubicapp_preview_part.dart';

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
  // ignore: unused_field
  Map<String, String>? _previousFilesBackup; // snapshot before AI edits; undo wiring pending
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
  /// setState bridge for part-file extensions (extensions cannot
  /// call the protected [State.setState] directly).
  void _refresh(VoidCallback fn) {
    if (mounted) setState(fn);
  }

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




} // _CubicAppBuilderViewState (remaining methods live in part files)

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


