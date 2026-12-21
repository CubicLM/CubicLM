part of 'agent_workspace_view.dart';

extension _AgentWorkspaceChrome on _AgentWorkspaceViewState {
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

}
