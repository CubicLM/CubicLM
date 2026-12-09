import 'dart:async';
import 'dart:convert';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../core/assets_data.dart';
import '../controllers/agent_controller.dart';
import '../controllers/settings_controller.dart';
import '../core/colors.dart';
import '../services/cloud_service.dart';
import '../services/cubicweb/cubicweb_logger.dart';
import '../services/inference_service.dart';
import '../services/runtime/cli_manager.dart';
import '../services/runtime/project_detector.dart';
import 'system_logs_view.dart';
import 'runtime/runtime_setup_view.dart';
import '../services/app_log_service.dart';
import '../utils/syntax_highlight.dart';
import 'package:simple_icons/simple_icons.dart';
import 'cubicweb/framework_icons.dart';
import 'cubicweb/agent_preview.dart';
import 'cubicweb/dependency_updates_view.dart';
import 'cubicweb/chat_activity_card.dart';
import 'cubicweb/chat_export.dart';
import 'cubicweb/chat_plan_diff.dart';
import 'cubicweb/file_editor_card.dart';
import 'cubicweb/streaming_file_card.dart';
import 'cubicweb/file_card_models.dart';
import 'cubicweb/project_sheets.dart';
import 'cubicweb/project_setup_sheets.dart';
import 'cubicweb/project_tools_sheets.dart';
import 'cubicweb/templates_gallery_view.dart';
import 'cubicweb/version_timeline.dart';
import 'cubicweb/diff_view.dart';
import 'cubicweb/responsive_grid_view.dart';
import 'cubicweb/knowledge_graph_view.dart';
import '../widgets/cli_sheets.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../services/agent_workspace.dart';
import '../theme/design_tokens.dart';
import '../utils/app_snackbar.dart';
import '../utils/export_file.dart';
import '../utils/code_format.dart';
import '../utils/prompt_export.dart';
import '../utils/web_templates.dart';
import '../widgets/app_ui.dart';
import '../widgets/model_switcher_sheet.dart';
import 'agent_ide_markdown.dart';

/// CubicWeb Builder — agentic website studio (Toolkit): prompt → project
/// → live localhost preview → console-error auto-fix loop.
///
/// Feature files (one per UI feature, so a bug is found in its own file):
///  - builder_chrome.dart            pane header + tab switch
///  - builder_composer.dart          suggestion chips + ask bar (send/queue/pause/agent)
///  - builder_home_pane.dart         Home tab (templates, recents, model)
///  - builder_chat_pane.dart         Chat transcript + message bubbles
///  - builder_chat_switcher.dart     chat switcher + find-in-chat
///  - builder_chat_activity.dart     prompt queue + in-chat terminal card
///  - builder_live_write.dart        live code-writing card
///  - builder_chat_actions.dart      error card, code-block actions, export
///  - builder_preview_pane.dart      output-only preview + tools bar
///  - builder_building_pane.dart     building overlay + mini terminal box
///  - builder_diagnosis.dart         diagnosis strip below preview
///  - builder_console_pane.dart      Console tab (console + terminal)
///  - builder_files_pane.dart        Files tab shell + new file/folder
///  - builder_file_tree.dart         file tree rendering + badges
///  - builder_file_connections.dart  Connected-files bar + refs
///  - builder_file_editor.dart       editor host (load future/cache)
///  - builder_files_console.dart     console log list
///  - agent_ide_mentions.dart        @file mentions overlay
///  - agent_ide_sheets.dart          builder sheets (settings etc.)
///  - agent_ide_command.dart         command palette + send logic
///  - agent_ide_dialogs.dart         dialogs
///  - builder_chat_widgets.dart      code-block renderer, thinking dots
part 'builder_chrome.dart';
part 'builder_composer.dart';
part 'builder_home_pane.dart';
part 'builder_chat_pane.dart';
part 'builder_chat_switcher.dart';
part 'builder_chat_activity.dart';
part 'builder_live_write.dart';
part 'builder_chat_actions.dart';
part 'builder_preview_pane.dart';
part 'builder_building_pane.dart';
part 'builder_diagnosis.dart';
part 'builder_console_pane.dart';
part 'builder_files_pane.dart';
part 'builder_file_tree.dart';
part 'builder_file_connections.dart';
part 'builder_file_editor.dart';
part 'builder_files_console.dart';
part 'builder_chat_widgets.dart';
part 'agent_ide_mentions.dart';
part 'agent_ide_sheets.dart';
part 'agent_ide_command.dart';
part 'agent_ide_dialogs.dart';
class AgentIdeView extends StatefulWidget {
  const AgentIdeView({super.key});

  @override
  State<AgentIdeView> createState() => _AgentIdeViewState();
}

class _AgentIdeViewState extends State<AgentIdeView> {
  /// setState bridge for `part` extensions (extensions cannot call the
  /// protected [State.setState] directly).
  void _refresh(VoidCallback fn) => setState(fn);

  late final AgentController c;
  final _promptCtrl = TextEditingController();
  final _askCtrl = TextEditingController();
  final _askFocus = FocusNode();
  final _chatSearchCtrl = TextEditingController();
  bool _chatSearchOn = false;
  String _chatQuery = '';
  // Terminal-in-chat: only lines the AI emits while busy (generating/
  // fixing) are captured and shown as a conversation card.
  int _termAnchor = 0;
  bool _termWasBusy = false;
  bool _termCardVisible = false;
  bool? _termExpandedOverride;
  final _termCtrl = TextEditingController();
  final _chatScroll = ScrollController();
  final _expandedFolders = <String>{}.obs;
  final _openTabs = <String>[].obs;
  String _tab = 'chat'; // chat (home) | preview | files | terminal
  String? _openFile;
  // Cached editor load future. GetX Obx builders re-run on every
  // parent rebuild (e.g. keyboard inset change) — a fresh future
  // would flip the FutureBuilder back to its loading spinner and
  // dispose the editor mid-typing, killing focus. Reuse until the
  // file or revision actually changes.
  String? _editorFutureKey;
  Future<String?>? _editorFuture;
  bool _previewFullscreen = false;
  bool? _diagOpen;
  String? _diagProjectId;
  String? _liveCardOpenPath;
  // "Writing code…" card: user-collapsed state (null = auto follow
  // the run: open while busy). Reset at each run start/end.
  bool? _liveCardCollapsed;
  // Per-file code pane heights inside the live card (drag to resize),
  // keyed by path; cleared with the card. Default 190.
  final _liveFileHeights = <String, double>{};
  OverlayEntry? _mentionOverlay;
  final _askLayer = LayerLink();
  String _devTab = 'console'; // console | terminal
  final _speech = stt.SpeechToText();
  bool _isListening = false;

  @override
  void initState() {
    super.initState();
    AppLogService.trackScreen('CubicWeb Builder');
    c = Get.isRegistered<AgentController>()
        ? Get.find<AgentController>()
        : Get.put(AgentController());

    // No project open yet → land on Home (templates/recents/scratch).
    if (c.project.value == null) _tab = 'home';

    _askCtrl.addListener(() {
      if (mounted) {
        setState(() {});
        _checkMentions();
      }
    });

    ever(c.generating, (_) {
      _termWatch();
      if (mounted) setState(() {});
    });
    ever(c.fixing, (_) {
      _termWatch();
      if (mounted) setState(() {});
    });
    // Stop pressed: busy drops immediately; when the cancelled flow
    // clears `stopping`, _termWatch drains the prompt queue.
    ever(c.stopping, (_) {
      _termWatch();
      if (mounted) setState(() {});
    });
    ever(c.project, (_) {
      if (mounted) setState(() {});
    });

    ever(c.transcript, (_) {
      if (!mounted) return;
      _scrollToBottom();
    });
    ever(c.buildSteps, (_) {
      if (!mounted) return;
      _scrollToBottom();
    });

    ever(c.streamingFiles, (_) {
      if (!mounted) return;
      if (_openFile == null && c.streamingFiles.isNotEmpty && _tab == 'files') {
        final path = c.streamingFiles.keys.first;
        if (!_openTabs.contains(path)) _openTabs.add(path);
        setState(() => _openFile = path);
      }
    });

    _termCtrl.addListener(() {
      if (mounted) setState(() {});
    });

    ever(c.requestAskFocus, (_) {
      if (!mounted) return;
      // Composer is Chat-tab-only: bring the user to it, then focus.
      if (_tab != 'chat') setState(() => _tab = 'chat');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _askFocus.requestFocus();
      });
    });

    // Never let a generation failure disappear into a tiny inline caption.
    ever(c.lastError, (err) {
      if (!mounted || err == null || err.trim().isEmpty) return;
      AppSnackbar.showTop('Builder error', _friendlyError(err));
    });

    // Success celebration
    ever(c.generating, (busy) {
      if (!busy && c.lastError.value == null && c.project.value != null) {
        AppSnackbar.showTop('Project Live', 'Your changes have been deployed successfully! ✨', logHistory: false);
      }
    });

    unawaited(c.ensureTerminalWelcome());

    ever(c.detectedCliId, (_) {
      if (!mounted) return;
      final id = c.detectedCliId.value;
      if (id == null || id.isEmpty) return;
      c.detectedCliId.value = null;
      try {
        final m = Get.find<CliManagerService>().manifestById(id);
        if (m == null) return;
        showCliDetectedDialog(m, c.detectedCliVersion.value ?? '');
      } catch (_) {}
    });
  }


  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        // Fullscreen preview exits first.
        if (_previewFullscreen) {
          _togglePreviewFullscreen();
          return;
        }
        // Stepwise back: any builder tab → Home first; Home → exit
        // to Toolkit via the route pop below.
        if (_tab != 'home') {
          setState(() => _tab = 'home');
        } else {
          Navigator.of(context).pop();
        }
      },
      child: Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        // Stepwise back is handled by the PopScope above (system back
        // never reaches this key handler reliably).
        final isMod = HardwareKeyboard.instance.isControlPressed ||
            HardwareKeyboard.instance.isMetaPressed;
        if (isMod && event.logicalKey == LogicalKeyboardKey.enter) {
          _sendFromAskBar();
          return KeyEventResult.handled;
        }
        if (isMod && event.logicalKey == LogicalKeyboardKey.digit1) {
          setState(() => _tab = 'home');
          return KeyEventResult.handled;
        }
        if (isMod && event.logicalKey == LogicalKeyboardKey.digit2) {
          setState(() => _tab = 'preview');
          return KeyEventResult.handled;
        }
        if (isMod && event.logicalKey == LogicalKeyboardKey.keyK) {
          _showCommandPalette(context, isDark);
          return KeyEventResult.handled;
        }
        if (isMod && event.logicalKey == LogicalKeyboardKey.digit3) {
          setState(() => _tab = 'files');
          return KeyEventResult.handled;
        }
        if (isMod && event.logicalKey == LogicalKeyboardKey.digit4) {
          setState(() => _tab = 'chat');
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Scaffold(
        appBar: _previewFullscreen && _tab == 'preview'
            ? null
            : AppBar(
          // Explicit colors: theme-token resolution left this bar
          // washed-out/invisible on some devices. Rebuilds are driven
          // by setState (project changes already call it via `ever`).
          backgroundColor: isDark ? AppColors.surface : Colors.white,
          foregroundColor: isDark ? Colors.white : Dt.textPrimary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Builder(builder: (context) {
            final p = c.project.value;
            final titleColor = isDark ? Colors.white : Dt.textPrimary;
            final subColor = isDark ? Colors.white60 : Dt.textSecondary;
            if (p == null) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('CubicWeb Builder',
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w800, color: titleColor)),
                  Text('Agent IDE',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: subColor)),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w800, color: titleColor)),
                Text('${p.framework} · ${c.files.length} files',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: subColor)),
              ],
            );
          }),
          actions: [
            Row(mainAxisSize: MainAxisSize.min, children: [
                // 1. Project Management Group
                IconButton(
                  tooltip: 'New project',
                  icon: const Icon(LucideIcons.plusCircle, size: 20, color: Dt.accent),
                  onPressed: _newProjectReset,
                ),
                
                // Preview-related AI tools (Polish / Auto-fix / Inspect /
                // Auto-Test) live in the Preview tab's bottom toolbar.

                // 3. Configuration Menu
                PopupMenuButton<String>(
                  tooltip: 'Configuration',
                  icon: const Icon(LucideIcons.settings2, size: 20, color: Dt.accent),
                  onSelected: (v) {
                    if (v == 'instructions') _showSystemPromptSheet(context);
                    if (v == 'brand') _showBrandIdentitySheet(context);
                    if (v == 'settings') showBuilderSettingsSheet(context);
                    if (v == 'history') showHistorySheet(context);
                    if (v == 'exportmd') _exportConversation('md');
                    if (v == 'exporthtml') _exportConversation('html');
                    if (v == 'exportpdf') _exportConversation('pdf');
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'instructions',
                      child: Row(children: [
                        Icon(LucideIcons.binary, size: 16, color: Dt.accent),
                        SizedBox(width: 12),
                        Text('System Instructions', style: TextStyle(fontSize: 14)),
                      ]),
                    ),
                    const PopupMenuItem(
                      value: 'brand',
                      child: Row(children: [
                        Icon(LucideIcons.palette, size: 16, color: Dt.accent),
                        SizedBox(width: 12),
                        Text('Brand Identity', style: TextStyle(fontSize: 14)),
                      ]),
                    ),
                    const PopupMenuItem(
                      value: 'history',
                      child: Row(children: [
                        Icon(LucideIcons.history, size: 16, color: Dt.accent),
                        SizedBox(width: 12),
                        Text('Snapshot History', style: TextStyle(fontSize: 14)),
                      ]),
                    ),
                    const PopupMenuItem(
                      value: 'settings',
                      child: Row(children: [
                        Icon(LucideIcons.sliders, size: 16, color: Dt.accent),
                        SizedBox(width: 12),
                        Text('Builder Settings', style: TextStyle(fontSize: 14)),
                      ]),
                    ),
                    const PopupMenuItem(
                      value: 'exportmd',
                      child: Row(children: [
                        Icon(LucideIcons.fileText, size: 16, color: Dt.accent),
                        SizedBox(width: 12),
                        Text('Export Chat (.md)', style: TextStyle(fontSize: 14)),
                      ]),
                    ),
                    const PopupMenuItem(
                      value: 'exporthtml',
                      child: Row(children: [
                        Icon(LucideIcons.globe, size: 16, color: Dt.accent),
                        SizedBox(width: 12),
                        Text('Export Chat (.html)', style: TextStyle(fontSize: 14)),
                      ]),
                    ),
                    const PopupMenuItem(
                      value: 'exportpdf',
                      child: Row(children: [
                        Icon(LucideIcons.fileText, size: 16, color: Dt.accent),
                        SizedBox(width: 12),
                        Text('Export Chat (.pdf)', style: TextStyle(fontSize: 14)),
                      ]),
                    ),
                  ],
                ),
            ]),
            
            // 4. System Status & Logs
            Obx(() {
              final isDark = Theme.of(context).brightness == Brightness.dark;
              int n = 0;
              try {
                n = Get.find<CubicWebLogger>().unreadErrors.value;
              } catch (_) {}
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    tooltip: 'CubicWeb System Logs',
                    icon: Icon(LucideIcons.activity,
                        size: 20,
                        color: n > 0
                            ? AppColors.error
                            : (isDark
                                ? AppColors.textPrimary
                                : Dt.iconDefault)),
                    onPressed: () => Get.to(() => const SystemLogsView(),
                        transition: Transition.rightToLeft,
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic),
                  ),
                  if (n > 0)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 1),
                        constraints:
                            const BoxConstraints(minWidth: 16, minHeight: 16),
                        decoration: BoxDecoration(
                          color: AppColors.error,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: Theme.of(context).scaffoldBackgroundColor,
                              width: 1.5),
                        ),
                        child: Center(
                          child: Text(
                            n > 99 ? '99+' : '$n',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            }),

            // 5. Context Menu
            Obx(() {
              final hasP = c.project.value != null;
              final isDark = Theme.of(context).brightness == Brightness.dark;
              return PopupMenuButton<String>(
                tooltip: 'Project',
                icon: Icon(LucideIcons.folderGit2,
                    color: hasP
                        ? (isDark ? AppColors.textPrimary : Dt.iconDefault)
                        : Theme.of(context).hintColor.withValues(alpha: 0.45)),
                onSelected: (v) =>
                    onProjectMenu(context, v, promptCtrl: _promptCtrl),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'switch',
                    child: Text('Switch project (${c.projectsOf().length})',
                        style: GoogleFonts.plusJakartaSans(fontSize: 14)),
                  ),
                  PopupMenuItem(
                    value: 'export',
                    enabled: hasP,
                    child: const Text('Export ZIP',
                        style: TextStyle(fontSize: 14)),
                  ),
                  PopupMenuItem(
                    value: 'rename',
                    enabled: hasP,
                    child: const Text('Rename project',
                        style: TextStyle(fontSize: 14)),
                  ),
                  PopupMenuItem(
                    value: 'fork',
                    enabled: hasP,
                    child: const Text('Fork project',
                        style: TextStyle(fontSize: 14)),
                  ),
                  PopupMenuItem(
                    value: 'deploy',
                    enabled: hasP,
                    child: const Text('Deploy to web',
                        style: TextStyle(fontSize: 14)),
                  ),
                  PopupMenuItem(
                    value: 'share',
                    enabled: hasP,
                    child: const Text('Share project ZIP',
                        style: TextStyle(fontSize: 14)),
                  ),
                  PopupMenuItem(
                    value: 'github',
                    enabled: hasP,
                    child: const Text('Export to GitHub',
                        style: TextStyle(fontSize: 14)),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    enabled: hasP,
                    child: Text('Delete project',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 14, color: AppColors.error)),
                  ),
                ],
              );
            }),
            const SizedBox(width: 4),
          ],
        ),
        body: Obx(() {
          final hasProject = c.project.value != null;
          // Fullscreen preview: only the WebView, immersive system UI.
          final fsUrl = c.previewUrl.value ?? '';
          if (_previewFullscreen &&
              _tab == 'preview' &&
              hasProject &&
              fsUrl.isNotEmpty) {
            return Stack(children: [
              Positioned.fill(
                child: AgentPreview(
                  url: fsUrl,
                  pickMode: c.elementPickMode.value,
                  onConsoleError: (e) => c.onConsoleError(e),
                  onElementPicked: (info) => c.onElementPicked(info),
                  onToggleFullscreen: _togglePreviewFullscreen,
                  isFullscreen: true,
                ),
              ),
              Positioned(
                top: MediaQuery.paddingOf(context).top + 52,
                right: 12,
                child: FloatingActionButton.small(
                  heroTag: 'exitFullscreen',
                  tooltip: 'Exit full screen',
                  onPressed: _togglePreviewFullscreen,
                  backgroundColor: Colors.black.withValues(alpha: 0.55),
                  foregroundColor: Colors.white,
                  child: const Icon(LucideIcons.minimize2, size: 16),
                ),
              ),
            ]);
          }
          final wide =
              MediaQuery.sizeOf(context).width >= 900 && hasProject;
          if (wide) {
            return Row(children: [
              VersionTimeline(isDark: isDark),
              Expanded(
                child: Column(children: [
                  Expanded(
                    child: Row(children: [
                      Expanded(
                        flex: 2,
                        child: Column(children: [
                          _paneHeader(context, isDark, 'CHAT', null),
                          Expanded(child: _chatPane(context, isDark)),
                        ]),
                      ),
                      Container(
                        width: 1,
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.07)
                            : Dt.hairline,
                      ),
                      Expanded(
                        flex: 3,
                        child: Column(children: [
                          _paneHeader(
                              context,
                              isDark,
                              _tab == 'home'
                                  ? 'HOME'
                                  : _tab == 'files'
                                      ? 'FILES'
                                      : _tab == 'console'
                                          ? 'CONSOLE'
                                          : _tab == 'grid'
                                              ? 'GRID'
                                              : _tab == 'graph'
                                                  ? 'MIND MAP'
                                                  : 'LIVE PREVIEW',
                              _workspaceTabs(context, isDark)),
                          Expanded(
                            child: _tab == 'home'
                                ? _emptyBuilderHome(context, isDark)
                                : _tab == 'files'
                                ? _filesPane(context, isDark)
                                : _tab == 'console'
                                    ? _consoleTabPane(context, isDark)
                                    : _tab == 'grid'
                                        ? ResponsiveGridView(url: c.previewUrl.value ?? '', isDark: isDark)
                                        : _tab == 'graph'
                                            ? KnowledgeGraphView(isDark: isDark, onFileClick: (f) => _openFileTab(f))
                                            : _previewPane(context, isDark, c.revision.value),
                          ),
                        ]),
                      ),
                    ]),
                  ),
                  _errorBanner(context, isDark),
                  _bottomMeter(context, isDark),
                  // Composer lives on the Chat tab only.
                  if (_tab == 'chat') _liveWriteCard(context, isDark),
                  if (_tab == 'chat') _promptQueueBar(context, isDark),
                  if (_tab == 'chat') _smartSuggestions(context, isDark),
                  if (_tab == 'chat') _askBar(context, isDark),
                ]),
              ),
            ]);
          }
          final mqSize = MediaQuery.sizeOf(context);
          final landscapeSplit = hasProject &&
              mqSize.width > mqSize.height &&
              (_tab == 'chat' || _tab == 'preview');
          return Column(children: [
            _tabSwitch(context, isDark),
            Expanded(
              child: landscapeSplit
                  ? Row(children: [
                      Expanded(
                        flex: 2,
                        child: Column(children: [
                          _paneHeader(context, isDark, 'CHAT', null),
                          Expanded(child: _chatPane(context, isDark)),
                        ]),
                      ),
                      Container(
                        width: 1,
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.07)
                            : Dt.hairline,
                      ),
                      Expanded(
                        flex: 3,
                        child: _previewPane(
                            context, isDark, c.revision.value),
                      ),
                    ])
                  : _tab == 'home'
                      ? _emptyBuilderHome(context, isDark)
                      : _tab == 'preview' && hasProject
                          ? _splitOrPreview(context, isDark)
                          : _tab == 'preview'
                              ? _previewPane(
                                  context, isDark, c.revision.value)
                              : _tab == 'files'
                                  ? _filesPane(context, isDark)
                                  : _tab == 'console'
                                      ? _consoleTabPane(context, isDark)
                                      : _tab == 'grid'
                                          ? ResponsiveGridView(
                                              url: c.previewUrl.value ?? '',
                                              isDark: isDark)
                                          : _tab == 'graph'
                                              ? KnowledgeGraphView(
                                                  isDark: isDark,
                                                  onFileClick: (f) =>
                                                      _openFileTab(f))
                                              : _chatPane(context, isDark),
            ),
            _errorBanner(context, isDark),
            _bottomMeter(context, isDark),
            // Composer lives on the Chat tab only.
            if (_tab == 'chat') _liveWriteCard(context, isDark),
                  if (_tab == 'chat') _promptQueueBar(context, isDark),
                  if (_tab == 'chat') _smartSuggestions(context, isDark),
            if (_tab == 'chat') _askBar(context, isDark),
          ]);
        }),
      ),
    ),
    );
  }


  @override
  void dispose() {
    if (_previewFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    AppLogService.untrackScreen('CubicWeb Builder');
    _promptCtrl.dispose();
    _askCtrl.dispose();
    _chatSearchCtrl.dispose();
    _askFocus.dispose();
    _termCtrl.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

}
