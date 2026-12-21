/// CubicLM Agentic Workspace — main agent screen (IDE layout).
///
/// OpenCode/Claude-Code-style working view for any imported project:
/// - Chat tab: prompt → general agent loop (cloud or on-device) with a
///   chat-style transcript, expandable tool cards, todo plan, and
///   per-file undo/accept + checkpoint rollback.
/// - Files tab: project tree, read-only viewer, changed-file diffs.
/// - Terminal tab: project-jailed shell through the same RunCommandTool
///   the agent uses (risk-classified + approval gated).
/// - Sidebar (desktop ≥840px): project switcher, import, checkpoints.
///
/// File tools are jailed to the selected project; pick none to run Q&A
/// without files.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:open_file/open_file.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../controllers/agent_runner_controller.dart';
import '../../controllers/file_watcher_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../core/colors.dart';
import '../../services/agent/agent_types.dart';
import '../../services/agent/workspace_capabilities.dart';
import '../../services/agent_workspace.dart';
import '../../services/diff/lcs_diff.dart';
import '../../services/file_manager/fs_entry.dart';
import '../../services/inference_service.dart';
import '../../services/preview_server.dart';
import '../../services/sandbox/sandbox_manager.dart';
import '../../services/tools/todo_tools.dart';
import '../../services/workspace/file_watcher.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/export_file.dart';
import '../../utils/preview_guard.dart';
import '../../utils/syntax_highlight.dart';
import '../../widgets/app_ui.dart';
import '../../widgets/attachment_preview.dart';
import '../../widgets/model_switcher_sheet.dart';
import '../chat/template_sheets.dart' show showAddToChatSheet;
import '../file_manager/pdf_file_viewer.dart';
import 'agent_terminal_pane.dart';
import 'diff_viewer.dart';

part 'agent_workspace_chat.dart';
part 'agent_workspace_diffs.dart';
part 'agent_workspace_tree.dart';
part 'agent_workspace_viewer.dart';
part 'agent_workspace_preview.dart';
part 'agent_workspace_terminal.dart';
part 'agent_workspace_cards.dart';
part 'agent_workspace_chrome.dart';
part 'agent_workspace_dialogs2.dart';
part 'agent_workspace_sidebar.dart';
part 'agent_workspace_bubbles.dart';
part 'agent_workspace_composer.dart';
part 'agent_workspace_switcher.dart';

/// Main agent workspace screen (reached from Toolkit → Agent Workspace).
class AgentWorkspaceView extends StatefulWidget {
  const AgentWorkspaceView({super.key});

  @override
  State<AgentWorkspaceView> createState() => _AgentWorkspaceViewState();
}

class _AgentWorkspaceViewState extends State<AgentWorkspaceView>
    with SingleTickerProviderStateMixin {
  late final AgentRunnerController controller;

  /// setState bridge for `part` extensions (extensions cannot call the
  /// protected [State.setState] directly).
  void _refresh(VoidCallback fn) {
    if (mounted) setState(fn);
  }
  late final TabController _tabs;
  final _promptCtrl = TextEditingController();
  final _promptFocus = FocusNode();
  final _chatScroll = ScrollController();
  final _expandedFolders = <String>{}.obs;
  final _expandedTools = <int>{}.obs;
  final _expandedReasoning = <int>{}.obs;
  final _fileFilterCtrl = TextEditingController();
  String _fileFilter = '';
  String? _openFile;

  // ── Embedded project terminal (real PTY, per-project session) ────
  final _termHandle = AgentTerminalHandle();
  String? _termCwd;
  String? _termCwdProject;

  /// Project the file watcher is currently following (null = stopped).
  String? _watchedPid;

  // ── File editor (write access inside the jail) ───────────────────
  bool _editing = false;
  String? _editPath;
  final _editCtrl = SyntaxHighlightingController(path: '');
  bool _editDirty = false;

  final _workers = <Worker>[];
  StreamSubscription<String>? _promptSub;

  bool get isWide => Get.width >= 840;

  /// Desktop/tablet 3-pane mode: Chat | Files/Terminal | Preview at once.
  /// Below 1200px the tab layout stays, so phones are unaffected.
  bool _splitView = true;
  bool get canSplit => Get.width >= 1200;
  bool get splitActive => isWide && canSplit && _splitView;

  @override
  void initState() {
    super.initState();
    controller = Get.isRegistered<AgentRunnerController>()
        ? Get.find<AgentRunnerController>()
        : Get.put(AgentRunnerController());
    _tabs = TabController(length: 4, vsync: this);
    _promptCtrl.text = controller.prompt.value;
    _promptCtrl.addListener(() => controller.prompt.value = _promptCtrl.text);
    // Mentions inserted from the Files tab land in prompt.value — mirror
    // them into the composer only while the user is not typing.
    _promptSub = controller.prompt.listen((v) {
      if (mounted && !_promptFocus.hasFocus && _promptCtrl.text != v) {
        _promptCtrl.text = v;
      }
    });
    _workers.addAll([
      ever(controller.projectId, (_) {
        _expandedFolders.clear();
        _openFile = null;
        controller.openFile.value = null;
        _editing = false;
        _editPath = null;
        _editDirty = false;
        _termCwd = null;
        _termCwdProject = null;
        _scrollToBottom();
      }),
      ever(controller.events, (_) => _scrollToBottom()),
      // Watch on every layout (narrow screens have no sidebar), so the
      // Preview tab can hot-reload even on phones.
      ever(controller.projectId, _syncWatcher),
    ]);
    _syncWatcher(controller.projectId.value);
    unawaited(controller.refreshFiles());
    unawaited(controller.refreshCheckpoints());
  }

  void _scrollToBottom() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_chatScroll.hasClients) return;
      _chatScroll.jumpTo(_chatScroll.position.maxScrollExtent);
    });
  }

  @override
  void dispose() {
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
    _promptSub?.cancel();
    _tabs.dispose();
    _promptCtrl.dispose();
    _promptFocus.dispose();
    _editCtrl.dispose();
    _fileFilterCtrl.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Obx(() {
          final name = controller.projectId.value == null
              ? 'No project'
              : (Get.find<AgentWorkspaceService>()
                      .projects
                      .firstWhereOrNull(
                          (p) => p.id == controller.projectId.value)
                      ?.name ??
                  'Project');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('CubicAgent Workspace',
                  style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800)),
              Text(name,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).hintColor)),
            ],
          );
        }),
        actions: [
          if (canSplit)
            IconButton(
              tooltip: _splitView ? 'Tab layout' : 'Split view (3 panes)',
              icon: Icon(
                _splitView
                    ? Icons.web_asset_outlined
                    : Icons.view_column_outlined,
                size: 19,
              ),
              onPressed: () => _refresh(() => _splitView = !_splitView),
            ),
          Obx(() => IconButton(
                tooltip: 'Chats',
                icon: const Icon(Icons.forum_outlined, size: 20),
                onPressed: controller.running.value
                    ? null
                    : () => _openChatSwitcher(context, controller, _promptCtrl),
              )),
          Obx(() => IconButton(
                tooltip: 'Deploy project',
                icon: const Icon(Icons.cloud_upload_outlined, size: 20),
                onPressed: controller.projectId.value == null ||
                        controller.running.value
                    ? null
                    : () => _showDeployDialog(context),
              )),
          Obx(() => IconButton(
                tooltip: 'Export project ZIP',
                icon: const Icon(Icons.folder_zip_outlined, size: 20),
                onPressed: controller.projectId.value == null ||
                        controller.running.value
                    ? null
                    : () => controller.exportProjectZip(),
              )),
        ],
      ),
      body: SafeArea(
        top: false,
        child: splitActive
            ? _splitLayout(context, isDark)
            : isWide
                ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 290,
                    child: _sidebar(context, isDark),
                  ),
                  const VerticalDivider(width: 1, color: Dt.hairline),
                  Expanded(
                    child: Column(
                      children: [
                        _agentActivityBanner(context, isDark),
                        _tabStrip(context, isDark),
                        _statusBar(context, isDark),
                        Expanded(
                          child: TabBarView(
                            controller: _tabs,
                            children: [
                              _chatPane(context, isDark),
                              // Reactive: a project import (or dropdown
                              // switch) sets controller.projectId AFTER this
                              // tab was built, so the panes must rebuild.
                              Obx(() => _filesPane(context, isDark)),
                              Obx(() => _terminalPane(context, isDark)),
                              Obx(() => _previewPane(context, isDark)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  _agentActivityBanner(context, isDark),
                  _tabStrip(context, isDark),
                  _statusBar(context, isDark),
                  Expanded(
                    child: TabBarView(
                      controller: _tabs,
                      children: [
                        _chatPane(context, isDark),
                        // Reactive: same reason as the wide layout.
                        Obx(() => _filesPane(context, isDark)),
                        Obx(() => _terminalPane(context, isDark)),
                        Obx(() => _previewPane(context, isDark)),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

}
