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
part 'agent_workspace_files.dart';
part 'agent_workspace_preview.dart';
part 'agent_workspace_terminal.dart';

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

  Future<void> _showDeployDialog(BuildContext context) async {
    final tokenCtrl = TextEditingController();
    var provider = 'vercel';
    try {
      final res = await Get.dialog<bool>(
        StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Deploy project'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Deploy current project files to a static host.'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: provider,
                  isDense: true,
                  decoration: const InputDecoration(labelText: 'Provider'),
                  items: const [
                    DropdownMenuItem(value: 'vercel', child: Text('Vercel')),
                    DropdownMenuItem(value: 'netlify', child: Text('Netlify')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => provider = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tokenCtrl,
                  decoration: InputDecoration(
                    labelText: provider == 'netlify'
                        ? 'Netlify Personal Access Token'
                        : 'Vercel API Token',
                    hintText: 'Enter personal access token',
                  ),
                  obscureText: true,
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Get.back(result: false),
                  child: const Text('Cancel')),
              FilledButton(
                onPressed: () => Get.back(result: true),
                style: FilledButton.styleFrom(backgroundColor: Dt.accent),
                child: const Text('Deploy'),
              ),
            ],
          ),
        ),
      );
      if (res == true && tokenCtrl.text.trim().isNotEmpty) {
        await controller.deployProject(provider, tokenCtrl.text.trim());
      }
    } finally {
      tokenCtrl.dispose();
    }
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

  /// Wide-screen 3-pane grid: Chat | Files/Terminal | Preview.
  /// Everything is live at once, so no tab switching while iterating.
  Widget _splitLayout(BuildContext context, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 5,
          child: Column(
            children: [
              _statusBar(context, isDark),
              Expanded(child: _chatPane(context, isDark)),
            ],
          ),
        ),
        const VerticalDivider(width: 1, color: Dt.hairline),
        Expanded(
          flex: 4,
          child: DefaultTabController(
            length: 2,
            child: Column(
              children: [
                _centerStrip(context, isDark),
                Expanded(
                  child: TabBarView(
                    children: [
                      Obx(() => _filesPane(context, isDark)),
                      Obx(() => _terminalPane(context, isDark)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1, color: Dt.hairline),
        Expanded(
          flex: 4,
          child: Obx(() => _previewPane(context, isDark)),
        ),
      ],
    );
  }

  /// Compact Files/Terminal switcher for the center pane (its own
  /// DefaultTabController, independent of the phone tab bar).
  Widget _centerStrip(BuildContext context, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16161E) : const Color(0xFFF7F7FA),
        border: Border(
          bottom: BorderSide(color: isDark ? Colors.white10 : Dt.hairline),
        ),
      ),
      child: TabBar(
        indicatorColor: Dt.accent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: GoogleFonts.plusJakartaSans(
            fontSize: 12, fontWeight: FontWeight.w700),
        unselectedLabelStyle: GoogleFonts.plusJakartaSans(
            fontSize: 12, fontWeight: FontWeight.w600),
        labelColor: Dt.accent,
        unselectedLabelColor: Theme.of(context).hintColor,
        tabs: const [
          Tab(text: 'Files', icon: Icon(LucideIcons.folderTree, size: 15)),
          Tab(text: 'Terminal', icon: Icon(LucideIcons.terminal, size: 15)),
        ],
      ),
    );
  }

  Widget _previewPane(BuildContext context, bool isDark) {
    return _AgentPreviewPane(
      key: ValueKey('preview-${controller.projectId.value}'),
      projectId: controller.projectId.value,
      isDark: isDark,
      onFixErrors: (errs) {
        _tabs.animateTo(0);
        unawaited(controller.runWithPrompt(
          'Fix these browser console errors in the project:\n\n$errs',
        ));
      },
    );
  }

  /// Slim floating status line: while the agent works, the Files / Terminal
  /// / Preview tabs still show what it is doing right now.
  Widget _agentActivityBanner(BuildContext context, bool isDark) {
    return AnimatedBuilder(
      animation: _tabs,
      builder: (context, _) {
        return Obx(() {
          final running = controller.running.value;
          final label = controller.activity.value;
          if (!running || splitActive || _tabs.index == 0) {
            return const SizedBox.shrink();
          }
          final text = label.isEmpty
              ? 'Agent working… ${controller.elapsed.value}'
              : label;
          return Container(
            height: 28,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Dt.accent.withValues(alpha: isDark ? 0.14 : 0.10),
              border: Border(
                bottom: BorderSide(
                    color: isDark ? Colors.white10 : Dt.hairline),
              ),
            ),
            child: Row(
              children: [
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                      strokeWidth: 1.8, color: Dt.accent),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.firaCode(
                        fontSize: 10.5, color: Dt.accent),
                  ),
                ),
                Text(
                  controller.elapsed.value,
                  style: GoogleFonts.firaCode(
                      fontSize: 10, color: Theme.of(context).hintColor),
                ),
              ],
            ),
          );
        });
      },
    );
  }

  Widget _tabStrip(BuildContext context, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16161E) : const Color(0xFFF7F7FA),
        border: Border(
          bottom: BorderSide(color: isDark ? Colors.white10 : Dt.hairline),
        ),
      ),
      child: TabBar(
        controller: _tabs,
        indicatorColor: Dt.accent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: GoogleFonts.plusJakartaSans(
            fontSize: 13, fontWeight: FontWeight.w700),
        unselectedLabelStyle: GoogleFonts.plusJakartaSans(
            fontSize: 13, fontWeight: FontWeight.w600),
        labelColor: Dt.accent,
        unselectedLabelColor: Theme.of(context).hintColor,
        tabs: const [
          Tab(text: 'Chat', icon: Icon(LucideIcons.messageSquare, size: 16)),
          Tab(text: 'Files', icon: Icon(LucideIcons.folderTree, size: 16)),
          Tab(text: 'Terminal', icon: Icon(LucideIcons.terminal, size: 16)),
          Tab(text: 'Preview', icon: Icon(LucideIcons.globe, size: 16)),
        ],
      ),
    );
  }

  // ── Sidebar (desktop) ────────────────────────────────────────────

  /// Thin status line under the tabs: where commands run, which project,
  /// and how many files the last run touched. Gives the workspace the
  /// at-a-glance context a desktop coding agent has.
  Widget _statusBar(BuildContext context, bool isDark) {
    return Obx(() {
      final pid = controller.projectId.value;
      AgentProject? project;
      try {
        if (pid != null && Get.isRegistered<AgentWorkspaceService>()) {
          project = Get.find<AgentWorkspaceService>()
              .projects
              .firstWhereOrNull((p) => p.id == pid);
        }
      } catch (_) {}
      var backend = 'host shell';
      try {
        if (Get.isRegistered<SandboxManager>()) {
          backend = Get.find<SandboxManager>().activeBackendName.value;
        }
      } catch (_) {}
      final changed = controller.changedFiles.length;
      final muted = isDark ? const Color(0xFF8A8A96) : const Color(0xFF6B7280);
      return Container(
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF101014) : const Color(0xFFF2F2F6),
          border: Border(
            bottom: BorderSide(
                color: isDark ? Colors.white10 : Dt.hairline),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: controller.running.value
                    ? Colors.orange
                    : Colors.green.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '${controller.running.value ? 'working' : backend}'
                '${project == null ? '' : ' · ${project.framework}'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.firaCode(fontSize: 10, color: muted),
              ),
            ),
            if (controller.gitBranch.value != null) ...[
              const SizedBox(width: 8),
              const Icon(LucideIcons.gitBranch, size: 10, color: Dt.accent),
              const SizedBox(width: 4),
              Text(
                controller.gitBranch.value!,
                style: GoogleFonts.firaCode(
                    fontSize: 10, color: Dt.accent, fontWeight: FontWeight.bold),
              ),
            ],
            const Spacer(),
            if (changed > 0)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Text(
                  '$changed changed',
                  style: GoogleFonts.firaCode(
                      fontSize: 10, color: Dt.accent),
                ),
              ),
            Text(
              '/help · !cmd',
              style: GoogleFonts.firaCode(fontSize: 10, color: muted),
            ),
          ],
        ),
      );
    });
  }

  Widget _sidebar(BuildContext context, bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _projectCard(context, isDark),
          const SizedBox(height: 12),
          _checkpointCard(context, isDark),
          const SizedBox(height: 12),
          _watcherCard(context, isDark),
        ],
      ),
    );
  }

  Widget _projectCard(BuildContext context, bool isDark) {
    final ws = Get.find<AgentWorkspaceService>();
    return Obx(() {
      final projects = ws.projects.toList();
      final pid = controller.projectId.value;
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: _cardBox(context, isDark),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.folderOpen, size: 15, color: Dt.accent),
                const SizedBox(width: 8),
                Text('Project',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12, fontWeight: FontWeight.w800)),
                const Spacer(),
                if (controller.importing.value)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                if (pid != null && !controller.running.value)
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    icon: const Icon(LucideIcons.moreVertical, size: 15),
                    tooltip: 'Project actions',
                    onSelected: (v) async {
                      if (v == 'rename') {
                        await _showRenameProjectDialog(context);
                      } else if (v == 'fork') {
                        await controller.forkCurrentProject();
                      } else if (v == 'delete') {
                        await _showDeleteProjectDialog(context);
                      } else if (v == 'checkpoints') {
                        _showMobileCheckpointsSheet(context, isDark);
                      }
                    },
                    itemBuilder: (_) => [
                      if (!isWide)
                        const PopupMenuItem(
                          value: 'checkpoints',
                          child: Text('Checkpoints & changes',
                              style: TextStyle(fontSize: 13)),
                        ),
                      const PopupMenuItem(
                        value: 'rename',
                        child: Text('Rename project',
                            style: TextStyle(fontSize: 13)),
                      ),
                      const PopupMenuItem(
                        value: 'fork',
                        child: Text('Fork project',
                            style: TextStyle(fontSize: 13)),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete project',
                            style: TextStyle(fontSize: 13, color: Colors.red)),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String?>(
              key: ValueKey('proj-dd-$pid-${projects.length}'),
              initialValue: pid,
              isDense: true,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  color: Theme.of(context).colorScheme.onSurface),
              decoration: InputDecoration(
                labelText: 'File tools jail here',
                isDense: true,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('No project (Q&A only)')),
                for (final p in projects)
                  DropdownMenuItem<String?>(
                      value: p.id,
                      child: Text(p.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: controller.running.value
                  ? null
                  : (v) => controller.selectProject(v),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8)),
                    icon: const Icon(LucideIcons.plus, size: 14),
                    label: const Text('New', style: TextStyle(fontSize: 12)),
                    onPressed: controller.importing.value ||
                            controller.running.value
                        ? null
                        : () => _showNewProjectDialog(context),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8)),
                    icon: const Icon(Icons.folder_open_rounded, size: 15),
                    label: const Text('Import', style: TextStyle(fontSize: 12)),
                    onPressed: controller.importing.value ||
                            controller.running.value
                        ? null
                        : () => controller.importFolder(),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8)),
                    icon: const Icon(LucideIcons.refreshCw, size: 14),
                    label: const Text('Rescan', style: TextStyle(fontSize: 12)),
                    onPressed: () => controller.refreshFiles(),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Future<void> _showNewProjectDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    var template = 'Static HTML';
    try {
      final ok = await Get.dialog<bool>(
        StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('New workspace project'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Project name',
                    hintText: 'Leave blank for auto name',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: template,
                  isDense: true,
                  decoration: const InputDecoration(labelText: 'Template'),
                  items: const [
                    DropdownMenuItem(
                        value: 'Static HTML',
                        child: Text('Static HTML / CSS / JS')),
                    DropdownMenuItem(
                        value: 'React ESM', child: Text('React ESM + Tailwind')),
                    DropdownMenuItem(
                        value: 'Flutter Web', child: Text('Flutter starter')),
                    DropdownMenuItem(
                        value: 'Python', child: Text('Python script sandbox')),
                    DropdownMenuItem(
                        value: 'Node', child: Text('Node.js script sandbox')),
                    DropdownMenuItem(
                        value: 'Android App',
                        child: Text('Android App (buildable APK)')),
                    DropdownMenuItem(
                        value: 'Blank', child: Text('Blank workspace')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => template = v);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Get.back(result: false),
                  child: const Text('Cancel')),
              FilledButton(
                onPressed: () => Get.back(result: true),
                style: FilledButton.styleFrom(backgroundColor: Dt.accent),
                child: const Text('Create'),
              ),
            ],
          ),
        ),
      );
      if (ok == true) {
        await controller.createTemplateProject(nameCtrl.text, template);
      }
    } finally {
      nameCtrl.dispose();
    }
  }

  Future<void> _showRenameProjectDialog(BuildContext context) async {
    final pid = controller.projectId.value;
    if (pid == null) return;
    final current = Get.find<AgentWorkspaceService>()
            .projects
            .firstWhereOrNull((p) => p.id == pid)
            ?.name ??
        '';
    final ctrl = TextEditingController(text: current);
    try {
      final ok = await Get.dialog<bool>(
        AlertDialog(
          title: const Text('Rename project'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          actions: [
            TextButton(
                onPressed: () => Get.back(result: false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Get.back(result: true),
                child: const Text('Rename')),
          ],
        ),
      );
      if (ok == true && ctrl.text.trim().isNotEmpty) {
        await controller.renameCurrentProject(ctrl.text.trim());
      }
    } finally {
      ctrl.dispose();
    }
  }

  Future<void> _showDeleteProjectDialog(BuildContext context) async {
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Delete project?'),
        content: const Text(
            'All workspace files and checkpoints for this project will be deleted.'),
        actions: [
          TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Get.back(result: true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.deleteCurrentProject();
    }
  }

  void _showMobileCheckpointsSheet(BuildContext context, bool isDark) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _checkpointCard(ctx, isDark),
              const SizedBox(height: 12),
              _watcherCard(ctx, isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _checkpointCard(BuildContext context, bool isDark) {
    if (controller.projectId.value == null) return const SizedBox.shrink();
    return Obx(() {
      final list = controller.checkpoints.toList();
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: _cardBox(context, isDark),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.history, size: 15, color: Dt.accent),
                const SizedBox(width: 8),
                Text('Checkpoints',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12, fontWeight: FontWeight.w800)),
                const Spacer(),
                Text('${list.length}',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        color: Theme.of(context).hintColor)),
              ],
            ),
            const SizedBox(height: 6),
            if (list.isEmpty)
              Text('None yet — one is saved before every agent run.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11, color: Theme.of(context).hintColor)),
            for (final cp in list.take(8))
              ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.save_outlined, size: 15),
                title: Text(
                  cp.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${DateTime.fromMillisecondsSinceEpoch(cp.timestampMs).toString().substring(0, 16)} · ${cp.fileCount} files',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 10, color: Theme.of(context).hintColor),
                ),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    tooltip: 'Restore',
                    icon: const Icon(Icons.restore_rounded,
                        size: 16, color: Dt.accent),
                    onPressed: controller.running.value
                        ? null
                        : () => controller.restoreCheckpoint(cp.id),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    icon: Icon(Icons.delete_outline_rounded,
                        size: 15, color: Colors.red.withValues(alpha: 0.8)),
                    onPressed: controller.running.value
                        ? null
                        : () => controller.deleteCheckpoint(cp.id),
                  ),
                ]),
              ),
          ],
        ),
      );
    });
  }

  Widget _watcherCard(BuildContext context, bool isDark) {
    return Obx(() {
      // Watching itself is started from initState/project switch (not here)
      // so narrow layouts without a sidebar get live reloads too.
      controller.projectId.value;
      final watcher = Get.find<FileWatcherController>();
      final changes = watcher.recentChanges.toList();
      if (changes.isEmpty) return const SizedBox.shrink();
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: _cardBox(context, isDark),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.activity, size: 15, color: Dt.accent),
                const SizedBox(width: 8),
                Text('File changes',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12, fontWeight: FontWeight.w800)),
                const Spacer(),
                GestureDetector(
                  onTap: () => watcher.clearChanges(),
                  child: Icon(Icons.close_rounded,
                      size: 14, color: Theme.of(context).hintColor),
                ),
              ],
            ),
            const SizedBox(height: 4),
            for (final c in changes.take(6))
              ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  switch (c.kind) {
                    FileChangeKind.added =>
                      Icons.add_circle_outline_rounded,
                    FileChangeKind.modified => Icons.edit_rounded,
                    FileChangeKind.removed =>
                      Icons.remove_circle_outline_rounded,
                  },
                  size: 14,
                  color: switch (c.kind) {
                    FileChangeKind.added => Colors.green,
                    FileChangeKind.modified => Dt.accent,
                    FileChangeKind.removed => Colors.red,
                  },
                ),
                title: Text(
                  c.path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.firaCode(fontSize: 11),
                ),
              ),
          ],
        ),
      );
    });
  }

  /// Start/stop the shared watcher when the project changes. Safe when the
  /// controller or service is not registered (fresh install / tests).
  void _syncWatcher(String? pid) {
    try {
      if (!Get.isRegistered<FileWatcherController>()) return;
      final watcher = Get.find<FileWatcherController>();
      if (pid == null || pid.isEmpty) {
        _watchedPid = null;
        if (watcher.isWatching.value) watcher.stopWatching();
        return;
      }
      if (_watchedPid == pid && watcher.isWatching.value) return;
      _watchedPid = pid;
      if (!Get.isRegistered<AgentWorkspaceService>()) return;
      final ws = Get.find<AgentWorkspaceService>();
      ws.dirFor(pid).then((dir) {
        if (_watchedPid != pid) return; // switched again meanwhile
        if (dir.existsSync()) watcher.startWatching(dir.path);
      });
    } catch (_) {}
  }

  BoxDecoration _cardBox(BuildContext context, bool isDark) => BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.grey.withValues(alpha: 0.25),
        ),
      );
}
